/// PAGE: HomePage
/// Single-screen lobby: identity, stats, match lists, play sheet and routing.
/// Used by app.dart once a player is signed in.
library;

import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/lobby_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../core/logic/lobby_group.dart';
import '../../core/models/app_exception.dart';
import '../../core/models/match_action.dart';
import '../../core/models/match_model.dart';
import '../../core/models/match_status.dart';
import '../../core/models/profile.dart';
import '../../core/services/match_service.dart';
import '../../core/services/push_service.dart';
import '../atoms/user_avatar.dart';
import '../molecules/lobby_match_card.dart';
import '../molecules/player_stats_strip.dart';
import '../organisms/account_sheet.dart';
import '../organisms/play_sheet.dart';
import '../organisms/waiting_room_dialog.dart';
import '../templates/home_template.dart';
import 'match_page.dart';
import 'presets_page.dart';
import 'setup_page.dart';

/// The Home screen; every visual block comes from a template or an organism.
class HomePage extends StatefulWidget {
  /// Creates the lobby around the three shared controllers.
  const HomePage({
    super.key,
    required this.authController,
    required this.themeController,
    required this.lobbyController,
    this.matchService,
    this.pushService,
    this.initialProfile,
    this.onActiveMatchChanged,
  });

  /// Key for the Edit Presets app bar icon.
  static const Key presetsKey = Key('home-presets');

  /// Key for the 1-tap light / dark toggle.
  static const Key themeKey = Key('home-theme-toggle');

  /// Key for the Account app bar icon.
  static const Key accountKey = Key('home-account');

  /// Key for the Play Now floating button.
  static const Key playFabKey = Key('home-play-fab');

  /// Auth controller that owns the signed-in session.
  final AuthController authController;

  /// Theme controller behind the 1-tap toggle and the account sheet.
  final ThemeController themeController;

  /// Lobby controller that owns the single Realtime stream.
  final LobbyController lobbyController;

  /// Service used for every lobby request; created lazily when null.
  final MatchService? matchService;

  /// Push service used for the account sheet status line.
  final PushService? pushService;

  /// Profile already loaded by the shell; when null the page loads it.
  final Profile? initialProfile;

  /// Reports the match id that is open, so the shell can mute its alerts.
  final ValueChanged<String?>? onActiveMatchChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

/// Holds the profile, the Active/History choice and the request helpers.
class _HomePageState extends State<HomePage> {
  MatchService? _createdService;
  Profile? _profile;
  bool _showHistory = false;
  bool _isSheetBusy = false;

  /// Match service handle, created only when a request actually runs.
  MatchService get _api =>
      widget.matchService ?? (_createdService ??= MatchService());

  /// Profile UUID of the signed-in player, or an empty string.
  String get _userId => widget.authController.userId ?? '';

  @override
  void initState() {
    super.initState();
    // 1. A profile handed in by the shell paints the first frame; otherwise the
    //    lobby controller loads my own profile for us.
    _profile = widget.initialProfile;
    if (_profile == null) {
      unawaited(widget.lobbyController.refreshOwnProfile());
    }
  }

  @override
  Widget build(BuildContext context) {
    // 1. The lobby and the session both decide what Home shows.
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.lobbyController,
        widget.authController,
      ]),
      builder: (BuildContext context, Widget? child) => _buildShell(context),
    );
  }

  /// The freshest own profile: the lobby controller's copy wins over the seed.
  Profile? get _liveProfile {
    // 1. The controller owns the counters once it has read the signed-in row.
    final Profile? live = widget.lobbyController.ownProfile;
    if (live != null) {
      return live;
    }

    // 2. Otherwise the profile handed in by the shell is shown, as long as it
    //    belongs to the player the lobby is grouped for.
    final Profile? seeded = _profile;
    if (seeded == null) {
      return null;
    }
    final String? viewerId = widget.lobbyController.viewerId;
    if (viewerId != null && viewerId != seeded.id) {
      return null;
    }
    return seeded;
  }

  /// Assembles the five HomeTemplate slots.
  Widget _buildShell(BuildContext context) {
    final LobbyController lobby = widget.lobbyController;
    final String? error = lobby.errorMessage;

    // 1. The optional alert keeps a lobby failure visible above the list.
    // 2. Everything else is a slot, so the template owns the layout.
    return HomeTemplate(
      appBar: _buildAppBar(context),
      alertSlot: error == null ? null : _buildAlert(context, error),
      statsSlot: _buildStats(context),
      listSlot: _buildList(context),
      floatingActionButton: _buildPlayButton(context),
    );
  }

  /// Avatar, handle, presets, the theme toggle and the account sheet.
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String username = _username();
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 1. The avatar and the handle identify the signed-in player.
    // 2. One tap flips the theme, the other two open the two surfaces.
    return AppBar(
      titleSpacing: 16,
      title: Row(
        children: <Widget>[
          UserAvatar(initial: username, size: 34, semanticLabel: username),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              username,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        IconButton(
          key: HomePage.presetsKey,
          tooltip: 'Formation presets',
          onPressed: _openPresets,
          icon: const Icon(Icons.dashboard_customize_outlined),
        ),
        IconButton(
          key: HomePage.themeKey,
          tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
          onPressed: () => widget.themeController.setThemeMode(
            isDark ? ThemeMode.light : ThemeMode.dark,
          ),
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
        ),
        IconButton(
          key: HomePage.accountKey,
          tooltip: 'Account',
          onPressed: _openAccountSheet,
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    );
  }

  /// The pinned stats strip with the Active / History toggle.
  Widget _buildStats(BuildContext context) {
    // 1. Reading the controller inside ListenableBuilder keeps the counters
    //    fresh when a finished match reloads my own profile.
    final Profile? profile = _liveProfile;

    // 2. Missing counters simply read as zero until the profile arrives.
    return PlayerStatsStrip(
      wins: profile?.wins ?? 0,
      losses: profile?.losses ?? 0,
      draws: profile?.draws ?? 0,
      showHistory: _showHistory,
      onTabChanged: (bool showHistory) =>
          setState(() => _showHistory = showHistory),
    );
  }

  /// The display name of the signed-in player, with calm fallbacks.
  String _username() {
    final Profile? profile = _liveProfile;
    if (profile != null && profile.username.isNotEmpty) {
      return profile.username;
    }
    final String? fromAuth = widget.authController.username;
    if (fromAuth != null && fromAuth.isNotEmpty) {
      return fromAuth;
    }
    return 'Player';
  }

  /// The scrollable Active or History list.
  Widget _buildList(BuildContext context) {
    final LobbyController lobby = widget.lobbyController;

    // 1. Loading wins, so an empty state never flashes before the first rows.
    if (lobby.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 2. History replaces the three active sections with the finished rows.
    if (_showHistory) {
      return _buildHistoryList(context, lobby);
    }

    // 3. Otherwise the sections render in the PRD order.
    return _buildActiveList(context, lobby);
  }

  /// Your Turn, Action Needed and Waiting, in that order.
  Widget _buildActiveList(BuildContext context, LobbyController lobby) {
    final List<Widget> children = <Widget>[];

    // 1. Walk the three active sections and keep the stream order inside each.
    for (final LobbyGroup group in LobbyGroup.activeOrder) {
      final List<MatchModel> matches = _matchesFor(lobby, group);
      if (matches.isEmpty) {
        continue;
      }
      children.add(
        _buildSectionHeader(context, '${group.label} (${matches.length})'),
      );
      for (final MatchModel match in matches) {
        children.add(_buildCard(lobby, match));
      }
    }

    // 2. An empty lobby explains the single next step.
    if (children.isEmpty) {
      children.add(
        _buildEmpty(
          context,
          'No open matches yet. Tap Play Now to create a room or post a '
          'challenge.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: children,
    );
  }

  /// The finished and cancelled matches with their result.
  Widget _buildHistoryList(BuildContext context, LobbyController lobby) {
    final List<MatchModel> matches = lobby.history;

    // 1. An empty History tab says so instead of showing a blank screen.
    if (matches.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: <Widget>[
          _buildEmpty(
            context,
            'Nothing in History yet. Finished and cancelled matches appear '
            'here.',
          ),
        ],
      );
    }

    // 2. Otherwise every row reuses the same lobby card.
    final List<Widget> children = <Widget>[
      _buildSectionHeader(context, 'History (${matches.length})'),
    ];
    for (final MatchModel match in matches) {
      children.add(_buildCard(lobby, match));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: children,
    );
  }

  /// The matches of one section, chosen without any conditional widget code.
  List<MatchModel> _matchesFor(LobbyController lobby, LobbyGroup group) {
    if (group == LobbyGroup.yourTurn) {
      return lobby.yourTurn;
    }
    if (group == LobbyGroup.actionNeeded) {
      return lobby.actionNeeded;
    }
    return lobby.waiting;
  }

  /// Small bold header above one section of cards.
  Widget _buildSectionHeader(BuildContext context, String label) {
    // 1. The header sits tight above its cards and never scrolls on its own.
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// One card, with every label resolved by the controller.
  Widget _buildCard(LobbyController lobby, MatchModel match) {
    // 1. The page only forwards values, so the molecule stays dumb.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LobbyMatchCard(
        title: lobby.cardTitle(match),
        opponentName: lobby.opponentNameFor(match),
        statusLabel: lobby.statusLabelFor(match),
        clockLabel: lobby.clockLabelFor(match),
        slotIndex: lobby.slotIndexOf(match.id),
        onTap: () => _openMatch(match),
      ),
    );
  }

  /// Friendly sentence for an empty list.
  Widget _buildEmpty(BuildContext context, String message) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Generous padding keeps the sentence in the middle of the space.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 8),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.military_tech_outlined,
            size: 42,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// Tinted banner that reports a lobby problem.
  Widget _buildAlert(BuildContext context, String message) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Wrapping text keeps a long message readable on a narrow phone.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        softWrap: true,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onErrorContainer,
        ),
      ),
    );
  }

  /// The Play Now button, disabled and renamed once the cap is reached.
  Widget _buildPlayButton(BuildContext context) {
    final bool isAtCap = widget.lobbyController.isAtCap;

    // 1. Five open matches mean no new room until one is freed.
    return FloatingActionButton.extended(
      key: HomePage.playFabKey,
      onPressed: isAtCap || _isSheetBusy ? null : _openPlaySheet,
      backgroundColor: isAtCap
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : null,
      icon: Icon(isAtCap ? Icons.lock_outline : Icons.play_arrow),
      label: Text(isAtCap ? '5 / 5 Full' : 'Play Now'),
    );
  }

  /// Routes a tapped card to the dialog, the setup page or the match page.
  Future<void> _openMatch(MatchModel match) async {
    // 1. A room still waiting for a player shows the invite code dialog.
    if (match.status == MatchStatus.waitingForOpponent) {
      await _showWaitingRoom(match);
      return;
    }

    // 2. Setup and the play phases push a full screen page.
    widget.onActiveMatchChanged?.call(match.id);
    try {
      if (match.status == MatchStatus.setup) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => SetupPage(
              matchId: match.id,
              viewerId: _userId,
              opponentName: widget.lobbyController.opponentNameFor(match),
              matchService: widget.matchService,
            ),
          ),
        );
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => MatchPage(
              matchId: match.id,
              viewerId: _userId,
              opponentName: widget.lobbyController.opponentNameFor(match),
              playerNames: widget.lobbyController.playerNames,
              matchService: widget.matchService,
            ),
          ),
        );
      }
    } finally {
      // 3. Clearing the id re-enables the floating notifications.
      widget.onActiveMatchChanged?.call(null);

      // 4. The match may have finished while it was open, so the lobby and my
      //    own counters are re-read before Home is visible again.
      unawaited(widget.lobbyController.refresh());
    }
  }

  /// Shows the six-character room code with Copy and Cancel Match.
  Future<void> _showWaitingRoom(MatchModel match) async {
    final String code = match.roomCode ?? '';
    final bool? shouldCancel = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => WaitingRoomDialog(
        title: widget.lobbyController.cardTitle(match),
        roomCode: code.isEmpty ? '------' : code,
        onCopy: () => _copyCode(code),
        onCancel: () => Navigator.of(dialogContext).pop(true),
      ),
    );

    // 1. Cancel returns true, so the match-action request runs here.
    if (shouldCancel == true) {
      await _cancelMatch(match.id);
    }
  }

  /// Copies the room code and confirms it with a SnackBar.
  Future<void> _copyCode(String code) async {
    if (code.isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: code));
    _showMessage('Room code $code copied.');
  }

  /// Pushes the formation library.
  Future<void> _openPresets() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const PresetsPage(),
      ),
    );
  }

  /// Opens the account sheet with the identity, theme and push status.
  Future<void> _openAccountSheet() async {
    final PushService? push = widget.pushService;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          widget.themeController,
          widget.authController,
        ]),
        builder: (BuildContext context, Widget? child) => AccountSheet(
          username: _username(),
          email: widget.authController.email ?? 'No email on file',
          themeMode: widget.themeController.mode,
          onThemeModeChanged: widget.themeController.setThemeMode,
          pushStatusLabel: _pushStatusLabel(push),
          isPushEnabled: push?.isReady ?? false,
          isSigningOut: widget.authController.isBusy,
          onSignOut: () {
            Navigator.of(sheetContext).pop();
            unawaited(widget.authController.signOut());
          },
        ),
      ),
    );
  }

  /// One plain sentence about the device notification state.
  String _pushStatusLabel(PushService? push) {
    // 1. Web and tests have no Firebase app, so say so plainly.
    if (push == null || !push.isSupported) {
      return 'Push notifications need the Android app.';
    }

    // 2. Otherwise report the registration state of this device.
    return push.isReady
        ? 'Push notifications are on for this device.'
        : 'Push notifications are off. Allow them in Android settings.';
  }

  /// Opens the two-tab play sheet after refreshing the public list.
  Future<void> _openPlaySheet() async {
    // 1. Refreshing first means the Public tab is never stale.
    if (_isSheetBusy) {
      return;
    }
    setState(() => _isSheetBusy = true);
    try {
      await widget.lobbyController.refreshPublicChallenges();
    } finally {
      if (mounted) {
        setState(() => _isSheetBusy = false);
      }
    }
    if (!mounted) {
      return;
    }

    // 2. The sheet only reports intent; every request runs on this page.
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _buildSheet(sheetContext),
    );
  }

  /// The PlaySheet with every callback already bound to a request.
  Widget _buildSheet(BuildContext sheetContext) {
    final LobbyController lobby = widget.lobbyController;
    final String username = _username();

    // 1. Each callback closes the sheet first so the request is visible.
    return SafeArea(
      child: PlaySheet(
        isAtCap: lobby.isAtCap,
        slotLabel: lobby.slotLabel,
        defaultRoomTitle: "$username's Room",
        defaultChallengeTitle: "$username's Challenge",
        publicChallenges: lobby.publicChallenges,
        onJoinByCode: (String code) {
          Navigator.of(sheetContext).pop();
          unawaited(_joinByCode(code));
        },
        onCreateRoom: (String title) {
          Navigator.of(sheetContext).pop();
          unawaited(_createRoom(title));
        },
        onPostChallenge: (String title) {
          Navigator.of(sheetContext).pop();
          unawaited(_postChallenge(title));
        },
        onJoinChallenge: (String matchId) {
          Navigator.of(sheetContext).pop();
          unawaited(_joinChallenge(matchId));
        },
        onCancelChallenge: (String matchId) {
          Navigator.of(sheetContext).pop();
          unawaited(_cancelMatch(matchId));
        },
      ),
    );
  }

  /// Creates a private room and shows the invite code straight away.
  Future<void> _createRoom(String title) async {
    try {
      // 1. The Edge Function returns the id and the six-character code.
      final CreatedMatch created = await _api.createMatch(
        matchType: MatchModel.typeRoom,
        roomName: title,
      );
      if (!mounted) {
        return;
      }

      final String code = created.roomCode ?? '';
      if (code.isEmpty) {
        _showMessage('Room created.');
        return;
      }

      // 2. The host can share the code without leaving the screen.
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) => WaitingRoomDialog(
          title: title.isEmpty ? 'Waiting room' : title,
          roomCode: code,
          onCopy: () => _copyCode(code),
          onCancel: () {
            Navigator.of(dialogContext).pop();
            unawaited(_cancelMatch(created.matchId));
          },
        ),
      );
    } on AppException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('We could not create the room. Please try again.');
    }
  }

  /// Joins a room by its six-character code.
  Future<void> _joinByCode(String code) => _runMatchRequest(
    () => _api.joinMatch(roomCode: code),
    'Joined room $code.',
  );

  /// Posts a public challenge with the optional taunt.
  Future<void> _postChallenge(String title) => _runMatchRequest(
    () => _api.createMatch(matchType: MatchModel.typePublic, roomName: title),
    'Challenge posted.',
  );

  /// Joins an open public challenge.
  Future<void> _joinChallenge(String matchId) => _runMatchRequest(
    () => _api.joinMatch(matchId: matchId),
    'Challenge joined.',
  );

  /// Cancels one of my own rooms or challenges.
  Future<void> _cancelMatch(String matchId) => _runMatchRequest(
    () => _api.matchAction(matchId: matchId, action: MatchAction.cancel),
    'Match cancelled.',
  );

  /// Runs one lobby request with the shared busy / error handling.
  Future<void> _runMatchRequest(
    Future<void> Function() request,
    String successMessage,
  ) async {
    // 1. One request at a time keeps the buttons honest.
    if (_isSheetBusy) {
      return;
    }
    setState(() => _isSheetBusy = true);
    try {
      await request();
      _showMessage(successMessage);
    } on AppException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('That did not go through. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSheetBusy = false);
      }
    }
  }

  /// Shows one floating SnackBar on the page messenger.
  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message, softWrap: true)));
  }
}
