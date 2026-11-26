/// MOLECULE: RpsPickGrid
/// Three-button Rock / Paper / Scissors selector with locked states.
/// Used by the lock-in dialog and the RpsBattlePanel.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/rps_pick.dart';
import '../../core/theme/app_theme.dart';

/// Lets one player choose a pick, or shows the already locked choice.
class RpsPickGrid extends StatelessWidget {
  /// Creates the pick grid for one RPS round.
  const RpsPickGrid({super.key, this.selected, this.lockedPick, this.onPick});

  /// Key for one pick button, used by the widget tests.
  static Key keyForPick(RpsPick pick) => Key('rps-pick-${pick.wireValue}');

  /// Pick highlighted before the player locks it in.
  final RpsPick? selected;

  /// Pick already locked in; null while the player may still choose.
  final RpsPick? lockedPick;

  /// Reports the tapped pick; null disables the grid.
  final ValueChanged<RpsPick>? onPick;

  /// True once the player has locked a pick for this round.
  bool get _isLocked => lockedPick != null;

  @override
  Widget build(BuildContext context) {
    // 1. Three equal columns keep the icons large and easy to tap.
    return Row(
      children: <Widget>[
        Expanded(child: _buildPick(context, RpsPick.rock)),
        const SizedBox(width: 8),
        Expanded(child: _buildPick(context, RpsPick.paper)),
        const SizedBox(width: 8),
        Expanded(child: _buildPick(context, RpsPick.scissors)),
      ],
    );
  }

  /// The icon that represents one pick.
  IconData _iconFor(RpsPick pick) {
    if (pick == RpsPick.rock) {
      return Icons.sports_mma_outlined;
    }
    if (pick == RpsPick.paper) {
      return Icons.description_outlined;
    }
    return Icons.content_cut_outlined;
  }

  /// One tappable pick button with its chosen or locked state.
  Widget _buildPick(BuildContext context, RpsPick pick) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Work out whether the button is chosen and whether it is enabled.
    final bool isChosen =
        lockedPick == pick || (lockedPick == null && selected == pick);
    final bool isEnabled = !_isLocked && onPick != null;
    final Color accent = isChosen ? AppTheme.moveHighlight : scheme.primary;

    // 2. Chosen buttons get a stronger tint and border.
    return Opacity(
      opacity: isEnabled || isChosen ? 1 : 0.4,
      child: GestureDetector(
        key: keyForPick(pick),
        behavior: HitTestBehavior.opaque,
        onTap: isEnabled ? () => onPick!(pick) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: isChosen
                ? accent.withValues(alpha: 0.16)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isChosen ? accent : scheme.outlineVariant,
              width: isChosen ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _iconFor(pick),
                size: 30,
                color: isChosen ? accent : scheme.onSurface,
              ),
              const SizedBox(height: 6),
              Text(
                pick.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isChosen ? accent : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(height: 16, child: _buildStateBadge(isChosen)),
            ],
          ),
        ),
      ),
    );
  }

  /// Small badge under the label: check when chosen, lock when locked.
  Widget _buildStateBadge(bool isChosen) {
    // 1. The locked pick shows a padlock so the state is unambiguous.
    if (_isLocked && isChosen) {
      return const Icon(
        Icons.lock_outline,
        size: 15,
        color: AppTheme.selectionOutline,
      );
    }

    // 2. A chosen but unlocked pick shows a check mark.
    if (!_isLocked && isChosen) {
      return const Icon(
        Icons.check_circle,
        size: 15,
        color: AppTheme.moveHighlight,
      );
    }
    return const SizedBox.shrink();
  }
}
