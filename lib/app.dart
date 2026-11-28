/// APP: SalpakanApp
/// Root widget: theme wiring, the session gate, the global keys and the
/// floating `Open` alerts for pushes and lobby transitions.
/// Used by main.dart; it owns the controllers for the whole app lifetime.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import 'controllers/auth_controller.dart';
import 'controllers/lobby_alert.dart';
import 'controllers/lobby_controller.dart';
import 'controllers/theme_controller.dart';
import 'core/config/app_env.dart';
import 'core/config/app_identity.dart';
import 'core/models/push_event.dart';
import 'core/models/push_event_type.dart';
import 'core/services/match_service.dart';
import 'core/services/push_service.dart';
import 'core/theme/app_theme.dart';
import 'ui/pages/auth_page.dart';
import 'ui/pages/home_page.dart';
import 'ui/pages/match_page.dart';
import 'ui/pages/setup_page.dart';
import 'ui/pages/splash_page.dart';

/// The MaterialApp shell with the two global keys and the alert wiring.
class SalpakanApp extends StatefulWidget {
  /// Creates the shell; every dependency is optional so tests stay offline.
  const SalpakanApp({
    super.key,
    this.authController,
    this.themeController,
    this.lobbyController,
    this.matchService,
    this.pushService,
    this.themePreferences,
    this.isConfigured,
    this.bootError,
  });

  /// Key for the configuration error line, used by the widget tests.
  static const Key configErrorKey = Key('app-config-error');

  /// True when a tapped push belongs to the SETUP phase, where the player still
  /// has to lock in a formation. Every other push opens the live match.
  static bool pushOpensSetup(PushEventType type) =>
      type == PushEventType.matchJoined || type == PushEventType.rpsReady;

  /// Controller override, mainly for the widget tests.
  final AuthController? authController;

  /// Controller override, mainly for the widget tests.
  final ThemeController? themeController;

  /// Controller override, mainly for the widget tests.
  final LobbyController? lobbyController;

  /// Service used by HomePage and by notification-opened match pages.
  final MatchService? matchService;

  /// Push service that feeds the foreground SnackBars.
  final PushService? pushService;

  /// Storage already loaded by main.dart, so the theme restores instantly.
  final SharedPreferences? themePreferences;

  /// Overrides AppEnv.isConfigured; used by the tests and by main.dart.
  final bool? isConfigured;

  /// Friendly message shown instead of the app when the boot failed.
  final String? bootError;

  @override
  State<SalpakanApp> createState() => _SalpakanAppState();
}

/// Owns the controllers, the global keys and the two alert subscriptions.
class _SalpakanAppState extends State<SalpakanApp> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final AuthController _auth;
  late final ThemeController _theme;
  late final LobbyController _lobby;

  /// One match service for Home and every screen a push tap opens. Without it
  /// a notification-opened MatchPage would have no stream to listen to.
  late final MatchService _matchService =
      widget.matchService ?? MatchService();

  StreamSubscription<PushEvent>? _pushSub;
  StreamSubscription<PushEvent>? _tapSub;
  StreamSubscription<LobbyAlert>? _alertSub;

  String? _activeMatchId;

  /// True when this build has credentials and no boot failure.
  bool get _isReady =>
      (widget.isConfigured ?? AppEnv.isConfigured) && widget.bootError == null;

  @override
  void initState() {
    super.initState();

    // 1. The controllers live for the whole app; tests may pass their own.
    _auth =
        widget.authController ??
        AuthController(pushService: widget.pushService);
    _theme =
        widget.themeController ??
        ThemeController(preferences: widget.themePreferences);
    _lobby =
        widget.lobbyController ??
        LobbyController(matchService: widget.matchService);

    // 2. A configured build restores the theme and the stored session.
    if (_isReady) {
      unawaited(_theme.restore());
      _auth.addListener(_handleAuthChanged);
      _listenToAlerts();
      unawaited(_auth.restoreSession());
    }
  }

  @override
  void dispose() {
    // 1. Every subscription and the owned controllers are released here.
    _auth.removeListener(_handleAuthChanged);
    _pushSub?.cancel();
    _tapSub?.cancel();
    _alertSub?.cancel();
    _auth.dispose();
    _theme.dispose();
    _lobby.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. A build without dart-defines (or a failed boot) explains itself.
    if (!_isReady) {
      return _buildConfigError();
    }

    // 2. The theme choice rebuilds MaterialApp, so both themes stay in sync.
    return ListenableBuilder(
      listenable: _theme,
      builder: (BuildContext context, Widget? child) => MaterialApp(
        title: AppIdentity.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _theme.mode,
        scaffoldMessengerKey: _messengerKey,
        navigatorKey: _navigatorKey,
        home: _buildSessionGate(),
      ),
    );
  }

  /// Splash, AuthPage or HomePage, depending on the restored session.
  Widget _buildSessionGate() {
    // 1. The splash covers the moment the stored session is being read.
    return ListenableBuilder(
      listenable: _auth,
      builder: (BuildContext context, Widget? child) {
        if (_auth.isRestoring) {
          return const SplashPage();
        }
        if (_auth.currentUser == null) {
          return AuthPage(controller: _auth);
        }
        return HomePage(
          authController: _auth,
          themeController: _theme,
          lobbyController: _lobby,
          matchService: _matchService,
          pushService: widget.pushService,
          onActiveMatchChanged: (String? matchId) => _activeMatchId = matchId,
        );
      },
    );
  }

  /// Starts or stops the per-player work whenever the session changes.
  void _handleAuthChanged() {
    final User? user = _auth.currentUser;

    // 1. Signing out stops the lobby stream and mutes the open match.
    if (user == null) {
      _activeMatchId = null;
      unawaited(_lobby.stop());
      return;
    }

    // 2. Signing in starts the single Realtime stream and the device token.
    unawaited(_lobby.start(user.id));
    final PushService? push = widget.pushService;
    if (push != null) {
      unawaited(push.initialize(userId: user.id));
    }
  }

  /// Subscribes to the three alert sources once, for the whole app.
  void _listenToAlerts() {
    final PushService? push = widget.pushService;
    if (push != null) {
      _pushSub = push.foregroundEvents.listen(
        (PushEvent event) =>
            _showAlert(matchId: event.matchId, message: event.snackBarMessage),
      );
      _tapSub = push.tapEvents.listen(
        (PushEvent event) => _openMatch(
          event.matchId,
          opensSetup: SalpakanApp.pushOpensSetup(event.type),
        ),
      );
    }
    _alertSub = _lobby.alerts.listen(
      (LobbyAlert alert) =>
          _showAlert(matchId: alert.matchId, message: alert.message),
    );
  }

  /// Shows a floating SnackBar with one `Open` action.
  void _showAlert({required String matchId, required String message}) {
    // 1. The match already on screen needs no notification.
    if (matchId.isEmpty || matchId == _activeMatchId) {
      return;
    }

    final ScaffoldMessengerState? messenger = _messengerKey.currentState;
    if (messenger == null) {
      return;
    }

    // 2. One alert at a time keeps the screen readable.
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, softWrap: true),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => _openMatch(matchId),
        ),
      ),
    );
  }

  /// Pushes the screen a push tap (or an `Open` action) should show.
  void _openMatch(String matchId, {bool opensSetup = false}) {
    final NavigatorState? navigator = _navigatorKey.currentState;
    final String viewerId = _auth.userId ?? '';

    // 1. Without a session there is nobody to show the match to.
    if (navigator == null || matchId.isEmpty || viewerId.isEmpty) {
      return;
    }

    // 2. SetupPage takes over before play starts and replaces itself with
    //    MatchPage as soon as the server leaves the SETUP status.
    final Widget page = opensSetup
        ? SetupPage(
            matchId: matchId,
            viewerId: viewerId,
            matchService: _matchService,
          )
        : MatchPage(
            matchId: matchId,
            viewerId: viewerId,
            playerNames: _lobby.playerNames,
            matchService: _matchService,
            onBackToHome: () => navigator.pop(),
          );

    // 3. The page remembers it is open so further alerts stay quiet.
    _activeMatchId = matchId;
    unawaited(
      navigator
          .push<void>(
            MaterialPageRoute<void>(
              builder: (BuildContext context) => page,
            ),
          )
          .whenComplete(() {
            _activeMatchId = null;
          }),
    );
  }

  /// The clean configuration error screen for a build without credentials.
  Widget _buildConfigError() {
    final List<String> missing = AppEnv.missingKeys;
    final String detail =
        widget.bootError ??
        (missing.isEmpty
            ? 'The backend could not start.'
            : 'Missing dart-defines: ${missing.join(', ')}.');

    // 1. A plain MaterialApp keeps the official title even in this state.
    return MaterialApp(
      title: AppIdentity.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.settings_suggest_outlined,
                    size: 56,
                    color: AppTheme.brass,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    AppIdentity.appName,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This build is not connected to Supabase yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    detail,
                    key: SalpakanApp.configErrorKey,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Run: flutter run '
                    '--dart-define-from-file=dart_defines.json',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
