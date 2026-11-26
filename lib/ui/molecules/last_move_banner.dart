/// MOLECULE: LastMoveBanner
/// Compact tappable row showing the last move and a move-log hint.
/// Used by ActiveMatchPanel directly under the board.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/outcome_labels.dart';
import '../../core/models/last_move_summary.dart';
import '../../core/theme/app_theme.dart';

/// A one-line summary of the most recent move that opens the move log.
class LastMoveBanner extends StatelessWidget {
  /// Creates the banner from the public last-move summary.
  const LastMoveBanner({super.key, required this.onTap, this.summary});

  /// Opens the scrollable MoveLogSheet.
  final VoidCallback onTap;

  /// Public summary of the last move, or null before the first move.
  final LastMoveSummary? summary;

  /// Text shown for the current summary, or the empty-state copy.
  String get _label {
    // 1. Before the first move there is only the move-log hint.
    final LastMoveSummary? move = summary;
    if (move == null) {
      return 'No moves yet · tap to open the move log';
    }

    // 2. Otherwise show both squares and the shared outcome label.
    final String outcome = OutcomeLabels.shortMoveOutcome(move.outcome);
    return '${move.from.squareName} → ${move.to.squareName} · $outcome';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The soft brass tint marks the banner as last-move information.
    final BoxDecoration decoration = BoxDecoration(
      color: AppTheme.lastMoveHighlight.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: AppTheme.lastMoveHighlight.withValues(alpha: 0.4),
      ),
    );

    // 2. History icon and chevron both hint that tapping opens the log.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: decoration,
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.history,
              size: 18,
              color: AppTheme.lastMoveHighlight,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _label,
                softWrap: true,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
