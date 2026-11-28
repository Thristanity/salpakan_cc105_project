/// PAGE: MatchPage
/// Live match screen: RPS, choose-first, active play, endgame and the move log.
/// Used by HomePage, SetupPage (handoff) and app.dart (notification opens).
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/app_exception.dart';
import '../../core/models/board_coordinate.dart';
import '../../core/models/match_action.dart';
import '../../core/models/match_model.dart';
import '../../core/models/match_side.dart';
import '../../core/models/match_status.dart';
import '../../core/models/move_log_entry.dart';
import '../../core/models/player_view.dart';
import '../../core/models/rps_pick.dart';
import '../../core/services/match_service.dart';
import '../atoms/status_pill.dart';
import '../organisms/active_match_panel.dart';
import '../organisms/choose_first_panel.dart';
import '../organisms/finished_match_panel.dart';
import '../organisms/move_log_sheet.dart';
import '../organisms/rps_battle_panel.dart';
import '../organisms/rules_cheat_sheet.dart';
import '../templates/board_template.dart';

/// Streams one match and one fog-of-war view into the BoardTemplate.
class MatchPage extends StatefulWidget {
  /// Creates the live match screen for one player.
  const MatchPage({
    super.key,
    required this.matchId,
    required this.viewerId,
    this.opponentName = 'Opponent',
    this.playerNames = const <String, String>{},
    this.matchService,
    this.matchStream,
    this.playerViewStream,
    this.moveLogLoader,
    this.onBackToHome,
  });

  /// Key for the `?` rules button in the app bar.
  static const Key rulesKey = Key('match-rules');

  /// Key for the move log button in the app bar.
  static const Key logKey = Key('match-log');

  /// Key for the "match unavailable" state.
  static const Key unavailableKey = Key('match-unavailable');

  /// Key for the first-load spinner.
  static const Key loadingKey = Key('match-loading');

  /// Key for the board spinner while the player view warms up.
  static const Key boardLoadingKey = Key('match-board-loading');

  /// Match being played.
  final String matchId;

  /// Profile UUID of the signed-in player.
  final String viewerId;

  /// Username used when the profile cache has no entry yet.
  final String opponentName;

  /// Cached usernames per profile UUID, handed to the move log.
  final Map<String, String> playerNames;

  /// Service used for streams and actions; created lazily when null.
  final MatchService? matchService;

  /// Test seam: the match stream instead of the filtered lobby stream.
  final Stream<MatchModel>? matchStream;

  /// Test seam: the fog-of-war stream instead of the service one.
  final Stream<PlayerView>? playerViewStream;

  /// Test seam: loads the move log without querying `moves`.
  final Future<List<MoveLogEntry>> Function()? moveLogLoader;

  /// Leaves the match; defaults to popping the page.
  final VoidCallback? onBackToHome;

  @override
  State<MatchPage> createState() => _MatchPageState();
}

/// Holds the two streams, the busy flag and the pick the player just sent.
class _MatchPageState extends State<MatchPage> {
  Stream<MatchModel>? _matchStream;
  Stream<PlayerView>? _viewStream;
  MatchService? _createdService;
  bool _isBusy = false;
  RpsPick? _pendingPick;
  int _pendingRound = 0;

  /// Match service handle, created only when an action actually runs.
  MatchService get _api =>
      widget.matchService ?? (_createdService ??= MatchService());

  @override
  void initState() {
    super.initState();

    // 1. Injected streams win, which is how the widget tests stay offline.
    _matchStream = widget.matchStream;
    _viewStream = widget.playerViewStream;

    // 2. Production uses the service, filtered to this match.
    final MatchService? service = widget.matchService;
    if (service != null) {
      _matchStream ??= service
          .watchMyMatches(widget.viewerId)
          .expand((List<MatchModel> matches) => matches)
          .where((MatchModel match) => match.id == widget.matchId);
      _viewStream ??= service.watchPlayerView(
        matchId: widget.matchId,
        playerId: widget.viewerId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Stream<MatchModel>? matchStream = _matchStream;

    // 1. Without a data source the page explains itself instead of crashing.
    if (matchStream == null) {
      return _buildUnavailable(context);
    }

    // 2. The match row drives the phase; the view drives the board.
    return StreamBuilder<MatchModel>(
      stream: matchStream,
      builder: (BuildContext context, AsyncSnapshot<MatchModel> matchSnapshot) {
        final MatchModel? match = matchSnapshot.data;
        if (match == null) {
          return _buildLoading(context);
        }
        return StreamBuilder<PlayerView>(
          stream: _viewStream,
          builder: (
            BuildContext context,
            AsyncSnapshot<PlayerView> viewSnapshot,
          ) => _buildShell(context, match, viewSnapshot.data),
        );
      },
    );
  }

  /// The full screen shell: app bar, info, phase content and the hint.
  Widget _buildShell(BuildContext context, MatchModel match, PlayerView? view) {
    final MatchSide side = _side(match);

    // 1. The app bar names the phase and owns the two help actions.
    final AppBar appBar = AppBar(
      title: Text(match.status.label),
      actions: <Widget>[
        IconButton(
          key: MatchPage.logKey,
          tooltip: 'Move log',
          onPressed: _openMoveLog,
          icon: const Icon(Icons.list_alt),
        ),
        IconButton(
          key: MatchPage.rulesKey,
          tooltip: 'Ranks and rules',
          onPressed: _openRules,
          icon: const Icon(Icons.help_outline),
        ),
      ],
    );

    // 2. Everything below the app bar is a slot on the shared template.
    return BoardTemplate(
      appBar: appBar,
      infoSlot: _buildInfo(context, match),
      boardSlot: _buildPhase(context, match, view, side),
      bottomSlot: _buildBottomHint(context, match),
      warningSlot: _buildWarning(context, match),
    );
  }

  /// Opponent name plus the six-character room code.
  Widget _buildInfo(BuildContext context, MatchModel match) {
    final String? roomCode = match.roomCode;

    // 1. The panels repeat the clocks, so only the two new facts show here.
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            'vs ${_opponentLabel(match)}',
            softWrap: true,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        if (roomCode != null && roomCode.isNotEmpty)
          StatusPill(
            label: roomCode,
            icon: Icons.meeting_room_outlined,
            isMuted: true,
          ),
      ],
    );
  }

  /// A draw offer or an expired clock, both of which need an answer.
  Widget? _buildWarning(BuildContext context, MatchModel match) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. An opponent draw offer is the one thing that needs an answer now.
    if (match.hasDrawOfferFor(widget.viewerId)) {
      return Text(
        '${_opponentLabel(match)} offered a draw. Accept or decline below.',
        softWrap: true,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      );
    }

    // 2. An expired clock unlocks the timeout claim for the waiting player.
    final bool isExpired =
        match.status == MatchStatus.active && match.hasExpired(DateTime.now());
    if (isExpired && !match.isMyTurn(widget.viewerId)) {
      return Text(
        'The 72-hour clock has expired. Claim the timeout to win.',
        softWrap: true,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      );
    }

    return null;
  }

  /// One sentence per phase that explains the next step.
  Widget _buildBottomHint(BuildContext context, MatchModel match) {
    final String hint;

    // 1. Each phase has exactly one useful instruction.
    if (match.status == MatchStatus.rps) {
      hint = 'Lose the round and you pick again. Ties replay the same round.';
    } else if (match.status == MatchStatus.chooseFirst) {
      hint = 'The toss winner decides who moves first.';
    } else if (match.status == MatchStatus.active) {
      hint =
          'Tap one of your pieces, then a green square, to move it one step.';
    } else if (match.status == MatchStatus.finished) {
      hint = 'The match is finished and the full board is revealed.';
    } else {
      hint = 'Waiting for the other player.';
    }

    return Text(
      hint,
      textAlign: TextAlign.center,
      softWrap: true,
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  /// Chooses the panel that matches the server status.
  Widget _buildPhase(
    BuildContext context,
    MatchModel match,
    PlayerView? view,
    MatchSide side,
  ) {
    // 1. RPS: pick grid plus the reveal summary.
    if (match.status == MatchStatus.rps) {
      return _buildRps(match, side);
    }

    // 2. Choose first: only the toss winner gets buttons.
    if (match.status == MatchStatus.chooseFirst) {
      return _buildChooseFirst(match);
    }

    // 3. Finished: the revealed board and the result banner.
    if (match.status == MatchStatus.finished) {
      return _buildFinished(match, view, side);
    }

    // 4. Active: the live board, or a spinner while the view warms up.
    if (match.status == MatchStatus.active) {
      return _buildActive(match, view, side);
    }

    // 5. Anything else (SETUP) waits for the setup page to finish.
    return _buildWaitingCard(context, match);
  }

  /// The RPS phase, with the picks that are already public.
  Widget _buildRps(MatchModel match, MatchSide side) {
    final int currentRound = match.rpsRound;

    // 1. A pick is public only when the reveal answers THIS round. The row
    //    keeps the previous reveal after a tie, so it must never be treated
    //    as a lock for the new round.
    final RpsPick? myRevealedNow = match.hasCurrentRpsReveal
        ? (side == MatchSide.sideA ? match.lastRpsAPick : match.lastRpsBPick)
        : null;
    final RpsPick? opponentRevealedNow = match.hasCurrentRpsReveal
        ? (side == MatchSide.sideA ? match.lastRpsBPick : match.lastRpsAPick)
        : null;

    // 2. The server ready round is the only proof that this player already
    //    answered the current round; the reveal is not proof of anything.
    final bool hasSubmitted = !match.owesRpsPick(side);
    final bool hasPending =
        _pendingPick != null && _pendingRound == currentRound;
    final bool hasLocked = hasSubmitted || hasPending;

    // 3. The highlighted pick is this round's pending pick, or the reveal.
    final RpsPick? lockedPick = hasPending ? _pendingPick : myRevealedNow;

    // 4. An older reveal that tied stays on screen as the tie banner while
    //    the three pick buttons stay unlocked for the new round.
    final bool isTie = match.isRpsTieReveal;

    return RpsBattlePanel(
      round: currentRound,
      opponentName: _opponentLabel(match),
      myLockedPick: lockedPick,
      opponentLockedPick: opponentRevealedNow,
      isLocked: hasLocked,
      isTie: isTie,
      tieRound: isTie ? match.lastRpsRevealRound : null,
      tiePick: isTie ? match.lastRpsAPick : null,
      isBusy: _isBusy,
      onLockIn: (RpsPick pick) => _lockPick(currentRound, pick),
    );
  }

  /// The choose-first phase, where the loser only watches.
  Widget _buildChooseFirst(MatchModel match) {
    final bool isChooser = match.rpsWinnerId == widget.viewerId;
    final String? opponentId = match.opponentIdFor(widget.viewerId);

    return ChooseFirstPanel(
      isChooser: isChooser,
      opponentName: _opponentLabel(match),
      isBusy: _isBusy,
      onChooseSelf: () => _chooseFirst(widget.viewerId),
      onChooseOpponent: () => _chooseFirst(opponentId ?? ''),
    );
  }

  /// The active phase: the live board, counters and the match actions.
  Widget _buildActive(MatchModel match, PlayerView? view, MatchSide side) {
    // 1. Without a board the panel has nothing to paint, so wait for it.
    if (view == null || !view.hasBoard) {
      return _buildBoardLoading();
    }

    final bool isMyTurn = match.isMyTurn(widget.viewerId);
    final bool hasOffer = match.hasDrawOfferFor(widget.viewerId);

    return ActiveMatchPanel(
      board: view.boardView,
      viewer: side,
      isMyTurn: isMyTurn,
      moveCount: match.moveCount,
      capturedCount: view.capturedEnemyCount,
      lostCount: view.capturedOwnCount,
      lastMove: view.lastMoveSummary,
      deadline: match.turnDeadline,
      roomCode: match.roomCode,
      isBusy: _isBusy,
      hasDrawOffer: hasOffer,
      drawOfferedByMe: match.drawOfferedBy == widget.viewerId,
      canClaimTimeout:
          !isMyTurn && match.hasExpired(DateTime.now()) && !hasOffer,
      onMove: _move,
      onOpenMoveLog: _openMoveLog,
      onOfferDraw: () => _action(MatchAction.offerDraw),
      onAcceptDraw: () => _action(MatchAction.acceptDraw),
      onDeclineDraw: () => _action(MatchAction.declineDraw),
      onResign: () => _action(MatchAction.resign),
      onClaimTimeout: () => _action(MatchAction.claimTimeout),
    );
  }

  /// The finished phase: the result banner over the revealed board.
  Widget _buildFinished(MatchModel match, PlayerView? view, MatchSide side) {
    // 1. The reveal needs the board the server stored for this player.
    if (view == null || !view.hasBoard) {
      return _buildBoardLoading();
    }

    return FinishedMatchPanel(
      board: view.boardView,
      viewer: side,
      viewerId: widget.viewerId,
      winnerId: match.winnerId,
      winReason: match.winReason,
      opponentName: _opponentLabel(match),
      onBackToHome: _backToHome,
    );
  }

  /// A calm card for any status the match page does not own yet.
  Widget _buildWaitingCard(BuildContext context, MatchModel match) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. A SETUP row means the setup page still has work to do.
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        'This match is ${match.status.label.toLowerCase()}. Open it from Home '
        'to continue.',
        textAlign: TextAlign.center,
        softWrap: true,
        style: TextStyle(fontSize: 13, color: scheme.onSurface),
      ),
    );
  }

  /// Small spinner used while the fog-of-war view is still arriving.
  Widget _buildBoardLoading() {
    // 1. A fixed height keeps the template from jumping when the board lands.
    return const SizedBox(
      key: MatchPage.boardLoadingKey,
      height: 220,
      child: Center(child: CircularProgressIndicator()),
    );
  }

  /// Sends one 1-square orthogonal move.
  Future<void> _move(BoardCoordinate from, BoardCoordinate to) async {
    await _run(
      (MatchService service) =>
          service.submitMove(matchId: widget.matchId, from: from, to: to),
    );
  }

  /// Locks one Rock / Paper / Scissors pick for the given round.
  Future<void> _lockPick(int round, RpsPick pick) async {
    // 1. Remember the pick with its round, so only that round looks locked.
    setState(() {
      _pendingPick = pick;
      _pendingRound = round;
    });

    // 2. A failed request must hand the buttons back instead of locking the
    //    player out of a round the server never received.
    final bool didSubmit = await _run(
      (MatchService service) =>
          service.submitRps(matchId: widget.matchId, pick: pick),
    );
    if (!didSubmit && mounted) {
      setState(() {
        _pendingPick = null;
        _pendingRound = 0;
      });
    }
  }

  /// Tells the server who takes the first move.
  Future<void> _chooseFirst(String firstPlayerId) async {
    if (firstPlayerId.isEmpty) {
      return;
    }
    await _run(
      (MatchService service) => service.chooseFirstPlayer(
        matchId: widget.matchId,
        firstPlayerId: firstPlayerId,
      ),
    );
  }

  /// Runs one match action, asking first when it cannot be undone.
  Future<void> _action(MatchAction action) async {
    // 1. Resign, timeout and cancel all need a confirmation.
    if (action.needsConfirmation && !await _confirm(action.label)) {
      return;
    }
    await _run(
      (MatchService service) =>
          service.matchAction(matchId: widget.matchId, action: action),
    );
  }

  /// Yes / no dialog for a destructive action.
  Future<bool> _confirm(String title) async {
    // 1. The safe choice is the text button, the final one is filled.
    final bool? answer = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('$title?'),
        content: const Text('This cannot be undone.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return answer == true;
  }

  /// Runs one service request with the shared busy and error handling.
  /// Returns true when the server accepted the request.
  Future<bool> _run(Future<void> Function(MatchService service) request) async {
    // 1. One request at a time keeps the board and the buttons honest.
    if (_isBusy) {
      return false;
    }
    setState(() => _isBusy = true);

    try {
      // 2. The service translates every failure into an AppException.
      await request(_api);
      return true;
    } on AppException catch (error) {
      _showMessage(error.message);
      return false;
    } catch (_) {
      _showMessage('That did not reach the server. Please try again.');
      return false;
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  /// Opens the move log sheet with a spinner until the query answers.
  Future<void> _openMoveLog() async {
    // 1. Starting the query first lets the sheet show its loading state.
    final Future<List<MoveLogEntry>> pending = _loadMoveLog();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => FutureBuilder<List<MoveLogEntry>>(
        future: pending,
        builder:
            (BuildContext context, AsyncSnapshot<List<MoveLogEntry>> snapshot) {
              // 2. A failed query becomes a readable line, never a red screen.
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'We could not load the move log.',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }

              return MoveLogSheet(
                entries: snapshot.data ?? const <MoveLogEntry>[],
                viewerId: widget.viewerId,
                playerNames: widget.playerNames,
                isLoading: snapshot.connectionState != ConnectionState.done,
              );
            },
      ),
    );
  }

  /// Loads the fog-of-war safe move list, through the seam when injected.
  Future<List<MoveLogEntry>> _loadMoveLog() {
    final Future<List<MoveLogEntry>> Function()? loader = widget.moveLogLoader;
    if (loader != null) {
      return loader();
    }
    return _api.fetchMoveLog(widget.matchId);
  }

  /// Opens the ranks and rules cheat sheet.
  Future<void> _openRules() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => const RulesCheatSheet(),
    );
  }

  /// Seat of the signed-in player; A only when the row is unreadable.
  MatchSide _side(MatchModel match) =>
      match.sideFor(widget.viewerId) ?? MatchSide.sideA;

  /// Username of the other player, using the cached map when it has one.
  String _opponentLabel(MatchModel match) {
    final String? opponentId = match.opponentIdFor(widget.viewerId);
    if (opponentId == null) {
      return widget.opponentName;
    }
    final String? name = widget.playerNames[opponentId];
    return name == null || name.isEmpty ? widget.opponentName : name;
  }

  /// Leaves the match, through the callback when the shell supplied one.
  void _backToHome() {
    final VoidCallback? callback = widget.onBackToHome;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).maybePop();
  }

  /// First-load spinner while the match row is still on its way.
  Widget _buildLoading(BuildContext context) {
    // 1. A plain scaffold keeps the back button available during the wait.
    return Scaffold(
      appBar: AppBar(title: const Text('Match')),
      body: const Center(
        key: MatchPage.loadingKey,
        child: CircularProgressIndicator(),
      ),
    );
  }

  /// Explains that the page was opened without a data source.
  Widget _buildUnavailable(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. This state only appears in a misconfigured or test build.
    return Scaffold(
      appBar: AppBar(title: const Text('Match')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'This match could not be opened. Return to Home and try again.',
            key: MatchPage.unavailableKey,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }

  /// Shows one floating SnackBar on the match messenger.
  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message, softWrap: true)));
  }
}
