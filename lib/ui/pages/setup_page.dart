/// PAGE: SetupPage
/// Locks in the 21-piece formation and Round-1 RPS pick, then hands the match
/// over to MatchPage as soon as the server leaves SETUP.
/// Used by HomePage when a match is in the SETUP status.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/logic/formation_draft.dart';
import '../../core/logic/formation_validator.dart';
import '../../core/models/app_exception.dart';
import '../../core/models/formation_placement.dart';
import '../../core/models/formation_validation_result.dart';
import '../../core/models/match_model.dart';
import '../../core/models/match_side.dart';
import '../../core/models/match_status.dart';
import '../../core/models/rps_pick.dart';
import '../../core/models/saved_formation.dart';
import '../../core/models/starter_formation.dart';
import '../../core/services/match_service.dart';
import '../organisms/formation_editor.dart';
import '../organisms/lock_in_rps_dialog.dart';
import '../templates/editor_template.dart';
import 'match_page.dart';

/// Owns the draft, the lock-in dialog and the Realtime hand-off.
class SetupPage extends StatefulWidget {
  /// Creates the setup screen for one match.
  const SetupPage({
    super.key,
    required this.matchId,
    required this.viewerId,
    this.matchService,
    this.matchStream,
    this.draft,
    this.opponentName = 'Opponent',
    this.onSubmitSetup,
  });

  /// Key for the pinned lock-in button.
  static const Key lockInKey = Key('setup-lock-in');

  /// Key for the banner shown while the opponent is still setting up.
  static const Key waitingBannerKey = Key('setup-waiting');

  /// Match being set up.
  final String matchId;

  /// Profile UUID of the signed-in player.
  final String viewerId;

  /// Service used for the stream and the submit; created lazily when null.
  final MatchService? matchService;

  /// Test seam: the match stream instead of the lobby Realtime stream.
  final Stream<MatchModel>? matchStream;

  /// Draft to edit; the page creates an empty one when it is null.
  final FormationDraft? draft;

  /// Username of the other player, printed on the waiting banner.
  final String opponentName;

  /// Test seam: submits the lock-in without calling the Edge Function.
  final Future<void> Function(List<FormationPlacement>, RpsPick)? onSubmitSetup;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

/// Holds the draft, the latest match row and the submit state.
class _SetupPageState extends State<SetupPage> {
  late final FormationDraft _draft;
  MatchService? _createdService;
  StreamSubscription<MatchModel>? _matchSub;
  MatchModel? _match;
  bool _isSubmitting = false;
  bool _hasSubmitted = false;
  bool _isWaiting = false;
  bool _isOpeningMatch = false;
  String? _error;

  /// Match service handle, created only when a request actually runs.
  MatchService get _api =>
      widget.matchService ?? (_createdService ??= MatchService());

  /// True while a half finished formation would be lost by leaving.
  bool get _hasUnsavedWork =>
      !_hasSubmitted && !_isWaiting && _draft.placedCount > 0;

  @override
  void initState() {
    super.initState();

    // 1. The page edits its own draft unless the caller supplied one.
    _draft = widget.draft ?? FormationDraft();

    // 2. One subscription watches the match for as long as we are here.
    _matchSub = _watchMatch().listen(
      _handleMatch,
      onError: (Object error) => debugPrint('[setup] stream error: $error'),
    );
  }

  @override
  void dispose() {
    // 1. Leaving the page must not leave a Realtime listener behind.
    _matchSub?.cancel();
    super.dispose();
  }

  /// Watches the one match, through the seam when a stream was injected.
  Stream<MatchModel> _watchMatch() {
    final Stream<MatchModel>? injected = widget.matchStream;
    if (injected != null) {
      return injected;
    }

    // 1. Production filters the single lobby stream by match id.
    return _api
        .watchMyMatches(widget.viewerId)
        .expand((List<MatchModel> matches) => matches)
        .where((MatchModel match) => match.id == widget.matchId);
  }

  @override
  Widget build(BuildContext context) {
    // 1. PopScope protects a half finished formation from a stray back tap.
    return PopScope(
      canPop: !_hasUnsavedWork,
      onPopInvokedWithResult: _handlePop,
      child: EditorTemplate(
        appBar: AppBar(title: const Text('Set up your formation')),
        statusSlot: _buildStatus(context),
        boardSlot: const SizedBox.shrink(),
        traySlot: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: FormationEditor(
            draft: _draft,
            savedFormations: const <SavedFormation>[],
            onDraftChanged: () => setState(() {}),
            onLoadStarter: _loadStarter,
            onLoadSaved: _loadSaved,
            onSave: _handleLockIn,
          ),
        ),
        actionBar: _buildActionBar(context),
      ),
    );
  }

  /// Applies one of the three read-only starter formations.
  void _loadStarter(StarterFormation preset) {
    // 1. The editor callback only has to copy the placements into the draft.
    setState(() => _draft.loadPlacements(preset.placements));
  }

  /// Applies a saved preset. Setup only offers the built-in starters, but the
  /// callback stays honest in case a preset list is passed in later.
  void _loadSaved(SavedFormation preset) {
    setState(() => _draft.loadPlacements(preset.placements));
  }

  /// The waiting banner or the last failure, shown under the app bar.
  Widget? _buildStatus(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The waiting banner explains why the screen no longer changes.
    if (_isWaiting) {
      return Container(
        key: SetupPage.waitingBannerKey,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
        ),
        child: Text(
          'Formation locked in. Waiting for ${widget.opponentName} to lock in; '
          'the match opens automatically.',
          softWrap: true,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
      );
    }

    // 2. Otherwise the only status worth showing is a failure.
    final String? error = _error;
    if (error == null) {
      return null;
    }
    return Text(
      error,
      softWrap: true,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: scheme.error,
      ),
    );
  }

  /// The pinned lock-in button, disabled while the request runs.
  Widget _buildActionBar(BuildContext context) {
    final bool isDisabled = _isSubmitting || _hasSubmitted;

    // 1. Locking in is the only way forward, so it never scrolls away.
    return FilledButton.icon(
      key: SetupPage.lockInKey,
      onPressed: isDisabled ? null : _handleLockIn,
      icon: Icon(
        _hasSubmitted ? Icons.lock_outline : Icons.gavel_outlined,
        size: 18,
      ),
      label: Text(
        _isSubmitting
            ? 'Locking in...'
            : (_hasSubmitted ? 'Locked in' : 'Lock in & Pick RPS'),
      ),
    );
  }

  /// Reacts to every Realtime tick for this match.
  void _handleMatch(MatchModel match) {
    if (!mounted) {
      return;
    }

    // 1. Remember the row so the payload can mirror the right seat.
    setState(() => _match = match);

    // 2. Past SETUP the match page owns the screen; never go back to Home.
    if (match.status == MatchStatus.rps ||
        match.status == MatchStatus.chooseFirst ||
        match.status == MatchStatus.active ||
        match.status == MatchStatus.finished) {
      _openMatchPage();
      return;
    }

    // 3. Still in SETUP after locking in means the opponent is not ready yet.
    if (_hasSubmitted && match.status == MatchStatus.setup) {
      setState(() => _isWaiting = true);
    }
  }

  /// Replaces this page with the live match page.
  void _openMatchPage() {
    // 1. A second tick must not push a second page.
    if (_isOpeningMatch) {
      return;
    }
    _isOpeningMatch = true;

    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => MatchPage(
          matchId: widget.matchId,
          viewerId: widget.viewerId,
          opponentName: widget.opponentName,
          matchService: widget.matchService,
        ),
      ),
    );
  }

  /// Validates the draft, then collects the Round-1 pick in the dialog.
  Future<void> _handleLockIn() async {
    // 1. Nothing is sent until the formation matches the arbiter roster.
    final FormationValidationResult validation = FormationValidator.validate(
      _draft,
    );
    if (!validation.isValid) {
      setState(() => _error = validation.firstIssue);
      return;
    }
    setState(() => _error = null);

    // 2. The dialog returns the pick, which is sent with the placements.
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => LockInRpsDialog(
        placedCount: _draft.placedCount,
        formationIssue: validation.firstIssue,
        onCancel: () => Navigator.of(dialogContext).pop(),
        onConfirm: (RpsPick pick) {
          Navigator.of(dialogContext).pop();
          unawaited(_submit(pick));
        },
      ),
    );
  }

  /// Sends the 21 placements and the pick, then waits for the opponent.
  Future<void> _submit(RpsPick pick) async {
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      // 1. Player B mirrors its rows before the server adds the +5 offset.
      final List<FormationPlacement> placements = _draft.toSetupPayload(
        _side(),
      );

      // 2. Tests replace the Edge Function call with a captured list.
      final Future<void> Function(List<FormationPlacement>, RpsPick)? seam =
          widget.onSubmitSetup;
      if (seam != null) {
        await seam(placements, pick);
      } else {
        await _api.submitSetup(
          matchId: widget.matchId,
          placements: placements,
          rpsPick: pick,
        );
      }

      if (!mounted) {
        return;
      }

      // 3. The banner explains the wait until the Realtime tick arrives.
      setState(() {
        _hasSubmitted = true;
        _isWaiting = true;
      });
    } on AppException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'We could not lock in your formation. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  /// Seat of the signed-in player, defaulting to A before the first tick.
  MatchSide _side() {
    final MatchModel? match = _match;
    if (match == null) {
      return MatchSide.sideA;
    }
    return match.playerA == widget.viewerId ? MatchSide.sideA : MatchSide.sideB;
  }

  /// Asks before a back gesture throws the placements away.
  Future<void> _handlePop(bool didPop, Object? result) async {
    if (didPop || !_hasUnsavedWork) {
      return;
    }

    // 1. Confirming is the only way to leave a half built formation.
    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Discard this formation?'),
        content: const Text('Your placements are not locked in yet.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }
}
