/// TEST: HomePage
/// Verifies the Active / History toggle, the five-slot cap on the Play button
/// and the waiting-room dialog.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salpakan_cc105_project/controllers/auth_controller.dart';
import 'package:salpakan_cc105_project/controllers/lobby_controller.dart';
import 'package:salpakan_cc105_project/controllers/theme_controller.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/profile.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/lobby_match_card.dart';
import 'package:salpakan_cc105_project/ui/molecules/player_stats_strip.dart';
import 'package:salpakan_cc105_project/ui/organisms/waiting_room_dialog.dart';
import 'package:salpakan_cc105_project/ui/pages/home_page.dart';

/// Builds one match row for a Home scenario.
MatchModel _match({
  String id = 'm-1',
  MatchStatus status = MatchStatus.active,
  String? currentTurnId,
  String? playerB = 'user-b',
  String? winnerId,
  String? roomName,
  String? roomCode,
  int moveCount = 0,
}) {
  return MatchModel(
    id: id,
    matchType: MatchModel.typeRoom,
    roomCode: roomCode,
    roomName: roomName,
    playerA: 'user-a',
    playerB: playerB,
    status: status,
    currentTurnId: currentTurnId,
    winnerId: winnerId,
    moveCount: moveCount,
  );
}

/// Creates a started lobby controller with the offline seams in place.
Future<LobbyController> _lobby() async {
  final LobbyController controller = LobbyController(
    streamFactory: (String userId) => const Stream<List<MatchModel>>.empty(),
    profileResolver: (Iterable<String> ids) async => <String, Profile>{
      for (final String id in ids) id: Profile(id: id, username: 'Kalaban'),
    },
    challengeLoader: (String? excludeUserId) async => <MatchModel>[],
    watchLifecycle: false,
  );
  await controller.start('user-a');
  return controller;
}

/// Creates a theme controller over an empty mock storage.
Future<ThemeController> _theme() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences preferences = await SharedPreferences.getInstance();
  return ThemeController(preferences: preferences);
}

/// Hosts the page with an already loaded profile, so no request is made.
Widget _host({required LobbyController lobby, required ThemeController theme}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: HomePage(
      authController: AuthController(),
      themeController: theme,
      lobbyController: lobby,
      initialProfile: const Profile(
        id: 'user-a',
        username: 'Bantay',
        wins: 3,
        losses: 1,
        draws: 1,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomePage', () {
    testWidgets('the Active / History toggle swaps the list', (
      WidgetTester tester,
    ) async {
      final LobbyController lobby = await _lobby();
      final ThemeController theme = await _theme();
      addTearDown(lobby.dispose);
      addTearDown(theme.dispose);

      lobby.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a', roomName: 'Friday night'),
        _match(
          id: 'm-2',
          status: MatchStatus.finished,
          winnerId: 'user-a',
          roomName: 'Old grudge',
          moveCount: 3,
        ),
      ]);
      await tester.pumpWidget(_host(lobby: lobby, theme: theme));
      await tester.pump();

      // 1. Active shows the Your Turn section and hides the finished match.
      expect(find.text('Bantay'), findsOneWidget);
      expect(find.text('Your Turn (1)'), findsOneWidget);
      expect(find.text('Friday night'), findsOneWidget);
      expect(find.text('Old grudge'), findsNothing);

      // 2. History swaps the list for the finished and cancelled rows.
      await tester.tap(find.byKey(PlayerStatsStrip.historyTabKey));
      await tester.pump();
      expect(find.text('History (1)'), findsOneWidget);
      expect(find.text('Old grudge'), findsOneWidget);
      expect(find.text('Friday night'), findsNothing);

      // 3. Back to Active restores the open match.
      await tester.tap(find.byKey(PlayerStatsStrip.activeTabKey));
      await tester.pump();
      expect(find.text('Friday night'), findsOneWidget);
    });

    testWidgets('five open matches disable the Play button', (
      WidgetTester tester,
    ) async {
      final LobbyController lobby = await _lobby();
      final ThemeController theme = await _theme();
      addTearDown(lobby.dispose);
      addTearDown(theme.dispose);

      lobby.applyMatches(<MatchModel>[
        for (int index = 0; index < 5; index += 1)
          _match(
            id: 'm-$index',
            currentTurnId: 'user-b',
            roomName: 'Room $index',
          ),
      ]);
      await tester.pumpWidget(_host(lobby: lobby, theme: theme));
      await tester.pump();

      // 1. The button reports the cap and refuses to open the sheet.
      expect(find.text('5 / 5 Full'), findsOneWidget);
      final FloatingActionButton button = tester.widget<FloatingActionButton>(
        find.byKey(HomePage.playFabKey),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('a waiting room opens the invite code dialog', (
      WidgetTester tester,
    ) async {
      final LobbyController lobby = await _lobby();
      final ThemeController theme = await _theme();
      addTearDown(lobby.dispose);
      addTearDown(theme.dispose);

      lobby.applyMatches(<MatchModel>[
        _match(
          id: 'm-1',
          status: MatchStatus.waitingForOpponent,
          playerB: null,
          roomCode: 'ABC123',
          roomName: 'My room',
        ),
      ]);
      await tester.pumpWidget(_host(lobby: lobby, theme: theme));
      await tester.pump();

      // 1. Tapping the card shows the code instead of opening a match page.
      await tester.tap(find.byType(LobbyMatchCard));
      await tester.pumpAndSettle();

      expect(find.byType(WaitingRoomDialog), findsOneWidget);
      expect(find.byKey(WaitingRoomDialog.roomCodeKey), findsOneWidget);
      expect(find.text('ABC123'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
