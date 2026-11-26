/// MOLECULE: CapturedCountRow
/// Compact "Captured N · Lost M" summary row for the match header.
/// Used by ActiveMatchPanel beside the match info pills.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Two small counters glued together by a middle dot.
class CapturedCountRow extends StatelessWidget {
  /// Creates the captured / lost row from two plain counts.
  const CapturedCountRow({
    super.key,
    required this.captured,
    required this.lost,
  });

  /// Enemy pieces the viewer has eliminated.
  final int captured;

  /// Own pieces the viewer has lost.
  final int lost;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle labelStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );

    // 1. Captured uses the green move highlight, lost uses the enemy tone.
    // 2. A middle dot keeps the whole summary on one compact row.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(Icons.gps_fixed, size: 14, color: AppTheme.moveHighlight),
        const SizedBox(width: 4),
        Text('Captured $captured', style: labelStyle),
        Text('  ·  ', style: labelStyle),
        const Icon(
          Icons.shield_outlined,
          size: 14,
          color: AppTheme.enemyPieceSurface,
        ),
        const SizedBox(width: 4),
        Text('Lost $lost', style: labelStyle),
      ],
    );
  }
}
