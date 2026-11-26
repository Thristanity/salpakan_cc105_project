/// ATOM: StatCounterBox
/// Compact numeric box for the Wins, Losses and Draws counters.
/// Used by PlayerStatsStrip on the single-screen Home page.
library;

import 'package:material_ui/material_ui.dart';

/// A rounded box showing one big number above a small label.
class StatCounterBox extends StatelessWidget {
  /// Creates one counter box from a label and a plain number.
  const StatCounterBox({
    super.key,
    required this.label,
    required this.value,
    this.accentColor,
  });

  /// Small caption such as `Wins`.
  final String label;

  /// The number shown in large type.
  final int value;

  /// Accent for the number and the tinted background.
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    // 1. Accent defaults to the scheme primary so both themes work.
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColor ?? scheme.primary;

    // 2. Number first and label underneath, centred in a compact box.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '$value',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
