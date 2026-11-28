/// TEST: Push tap routing
/// Verifies that a terminated or background notification tap opens SetupPage or
/// MatchPage, and that a foreground push shows the floating `Open` SnackBar.
/// Runs as part of flutter test.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:salpakan_cc105_project/app.dart';
import 'package:salpakan_cc105_project/controllers/auth_controller.dart';
import 'package:salpakan_cc105_project/controllers/lobby_controller.dart';
import 'package:salpakan_cc105_project/controllers/theme_controller.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/player_view.dart';
import 'package:salpakan_cc105_project/core/models/profile.dart';
import 'package:salpakan_cc105_project/core/models/push_event.dart';
import 'package:salpakan_cc105_project/core/models/push_event_type.dart';
import 'package:salpakan_cc105_project/core/services/auth_service.dart';
import 'package:salpakan_cc105_project/core/services/match_service.dart';
import 'package:salpakan_cc105_project/core/services/push_service.dart';
import 'package:salpakan_cc105_project/ui/pages/match_page.dart';
import 'package:salpakan_cc105_project/ui/pages/setup_page.dart';

/// Client that never sends a request, so these tests stay offline. Auth token
/// auto-refresh is disabled, otherwise its periodic timer outlives a test.
SupabaseClient _offlineClient() => SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

/// Push service whose streams are fed by hand instead of by Firebase.
class _FakePushService extends PushService {
  _FakePushService() : super(client: _offlineClient());

  /// Foreground pushes, normally from `FirebaseMessaging.onMessage`.
  final StreamController<PushEvent> foreground =
      StreamController<PushEvent>.broadcast();

  /// Tapped pushes, normally from `getInitialMessage` / `onMessageOpenedApp`.
  final StreamController<PushEvent> taps =
      StreamController<PushEvent>.broadcast();

  @override
  bool get isSupported => false;

  @override
  Stream<PushEvent> get foregroundEvents => foreground.stream;

  @override
  Stream<PushEvent> get tapEvents => taps.stream;

  /// Closes both test streams once the test is over.
  Future<void> closeStreams() async {
    await foreground.close();
    await taps.close();
  }
}

/// Auth service pinned to one signed-in viewer with no network calls.
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(client: _offlineClient());

  /// The player every routed page is opened for.
  static const User viewer = User(
    id: 'user-a',
    appMetadata: <String, dynamic>{},
    userMetadata: <String, dynamic>{'username': 'Bantay'},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );

  @override
  User? get currentUser => viewer;

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();
}

/// Match service that answers with empty results instead of hitting Supabase.
class _OfflineMatchService extends MatchService {
  _OfflineMatchService() : super(client: _offlineClient());

  @override
  Future<Profile?> fetchProfile(String userId) async => null;

  @override
  Stream<List<MatchModel>> watchMyMatches(String userId) =>
      const Stream<List<MatchModel>>.empty();

  @override
  Stream<PlayerView> watchPlayerView({
    required String matchId,
    required String playerId,
  }) => const Stream<PlayerView>.empty();
}

/// Boots the shell around the fakes and waits for the session gate.
Future<_FakePushService> _pumpShell(WidgetTester tester) async {
  // 1. One tall surface keeps the lobby and the editor fully laid out.
  tester.view.physicalSize = const Size(420, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // 2. The theme choice is restored from an empty preference store.
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences preferences = await SharedPreferences.getInstance();
  final ThemeController theme = ThemeController(preferences: preferences);

  // 3. The single lobby stream is empty and every read stays offline: routing
  //    never needs match rows, and Home still re-reads my own profile.
  final _OfflineMatchService matches = _OfflineMatchService();
  final LobbyController lobby = LobbyController(
    matchService: matches,
    streamFactory: (String userId) => const Stream<List<MatchModel>>.empty(),
    challengeLoader: (String? excludeUserId) async => <MatchModel>[],
    profileResolver: (Iterable<String> ids) async => <String, Profile>{},
    watchLifecycle: false,
  );

  final _FakePushService push = _FakePushService();
  addTearDown(push.closeStreams);

  await tester.pumpWidget(
    SalpakanApp(
      authController: AuthController(
        authService: _FakeAuthService(),
        pushService: push,
      ),
      themeController: theme,
      lobbyController: lobby,
      matchService: matches,
      pushService: push,
      isConfigured: true,
    ),
  );

  // 4. The splash reads the stored session, then Home takes over.
  for (int frame = 0; frame < 3; frame += 1) {
    await tester.pump();
  }

  return push;
}

/// Finishes the route transition without settling infinite spinners.
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('a terminated tap on your_turn opens the live match', (
    WidgetTester tester,
  ) async {
    final _FakePushService push = await _pumpShell(tester);

    // 1. The fake session restored, so Home is on screen and nothing is open.
    expect(find.text('Bantay'), findsOneWidget);
    expect(find.byType(MatchPage), findsNothing);
    expect(find.byType(SetupPage), findsNothing);

    // 2. getInitialMessage() reaches the shell through the tap stream.
    push.taps.add(
      const PushEvent(
        type: PushEventType.yourTurn,
        matchId: 'm-1',
        body: 'Kalaban made move 3.',
      ),
    );
    await _settleRoute(tester);

    // 3. The match page owns the screen and waits for the first row.
    expect(find.byType(MatchPage), findsOneWidget);
    expect(find.byKey(MatchPage.loadingKey), findsOneWidget);
    expect(find.byType(SetupPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a background tap on match_joined opens the setup page', (
    WidgetTester tester,
  ) async {
    final _FakePushService push = await _pumpShell(tester);
    expect(find.text('Bantay'), findsOneWidget);

    // 1. The opponent joined my room, so my formation is still owed.
    push.taps.add(
      const PushEvent(type: PushEventType.matchJoined, matchId: 'm-2'),
    );
    await _settleRoute(tester);

    // 2. SetupPage takes the screen, never the live match page.
    expect(find.byType(SetupPage), findsOneWidget);
    expect(find.text('Set up your formation'), findsOneWidget);
    expect(find.byType(MatchPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a background tap on rps_ready opens the setup page', (
    WidgetTester tester,
  ) async {
    final _FakePushService push = await _pumpShell(tester);
    expect(find.text('Bantay'), findsOneWidget);

    // 1. RPS readiness also lands in SETUP; the page hands over by itself.
    push.taps.add(
      const PushEvent(type: PushEventType.rpsReady, matchId: 'm-3'),
    );
    await _settleRoute(tester);

    expect(find.byType(SetupPage), findsOneWidget);
    expect(find.byType(MatchPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a background tap on match_finished opens the live match', (
    WidgetTester tester,
  ) async {
    final _FakePushService push = await _pumpShell(tester);
    expect(find.text('Bantay'), findsOneWidget);

    // 1. The endgame banner lives on the match page.
    push.taps.add(
      const PushEvent(type: PushEventType.matchFinished, matchId: 'm-4'),
    );
    await _settleRoute(tester);

    expect(find.byType(MatchPage), findsOneWidget);
    expect(find.byType(SetupPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a foreground push shows the floating Open SnackBar', (
    WidgetTester tester,
  ) async {
    final _FakePushService push = await _pumpShell(tester);
    expect(find.text('Bantay'), findsOneWidget);

    // 1. A foreground push becomes one floating SnackBar with an action.
    push.foreground.add(
      const PushEvent(
        type: PushEventType.drawOffered,
        matchId: 'm-5',
        body: 'Kalaban offered a draw.',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    expect(find.text('Kalaban offered a draw.'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);

    // 2. The action opens the same match the push points at.
    await tester.tap(find.text('Open'));
    await _settleRoute(tester);

    expect(find.byType(MatchPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 3. Let the SnackBar timer expire so no timer outlives the test.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });
}
