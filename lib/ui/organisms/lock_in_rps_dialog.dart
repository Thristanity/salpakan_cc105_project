/// ORGANISM: LockInRpsDialog
/// Dialog that confirms the 21-piece lock-in and collects the Round-1 RPS pick.
/// Used by SetupPage (Milestone 5) through showDialog.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/formation_draft.dart';
import '../../core/models/rps_pick.dart';
import '../../core/theme/app_theme.dart';
import '../molecules/rps_pick_grid.dart';

/// Explains the lock-in, warns about an invalid draft and shows the pick grid.
class LockInRpsDialog extends StatefulWidget {
  /// Creates the dialog from the current placement count and the page callbacks.
  const LockInRpsDialog({
    super.key,
    required this.placedCount,
    required this.onConfirm,
    required this.onCancel,
    this.formationIssue,
  });

  /// Key for the confirm button.
  static const Key confirmKey = Key('lock-in-confirm');

  /// Key for the cancel button.
  static const Key cancelKey = Key('lock-in-cancel');

  /// How many pieces are currently on the board.
  final int placedCount;

  /// The first validation problem, or null when the draft is legal.
  final String? formationIssue;

  /// Reports the chosen Rock, Paper or Scissors pick.
  final ValueChanged<RpsPick> onConfirm;

  /// Closes the dialog without sending anything.
  final VoidCallback onCancel;

  @override
  State<LockInRpsDialog> createState() => _LockInRpsDialogState();
}

/// Holds the pick chosen inside the dialog until the player confirms.
class _LockInRpsDialogState extends State<LockInRpsDialog> {
  /// Pick highlighted in the grid; null until the player taps one.
  RpsPick? _pick;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool hasIssue = widget.formationIssue != null;

    // 1. Summary line: placed count plus the validation warning when present.
    // 2. The RPS grid supplies the Round-1 pick.
    // 3. Confirm stays disabled until a pick exists.
    return AlertDialog(
      title: const Text('Lock in & pick RPS'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Pieces placed ${widget.placedCount} / ${FormationDraft.pieceCount}. '
            'Pick Rock, Paper or Scissors for Round 1.',
            softWrap: true,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          if (hasIssue) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              widget.formationIssue!,
              softWrap: true,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.enemyPieceSurface,
              ),
            ),
          ],
          const SizedBox(height: 14),
          RpsPickGrid(
            selected: _pick,
            onPick: (RpsPick pick) => setState(() => _pick = pick),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          key: LockInRpsDialog.cancelKey,
          onPressed: widget.onCancel,
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: LockInRpsDialog.confirmKey,
          onPressed: _pick == null ? null : () => widget.onConfirm(_pick!),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Lock in'),
        ),
      ],
    );
  }
}
