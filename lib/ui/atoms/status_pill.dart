/// ATOM: StatusPill
/// Compact rounded badge for one short state label.
/// Used by lobby cards, the match header and the info pills row.
library;

import 'package:material_ui/material_ui.dart';

/// A small tinted pill with an optional icon and one line of text.
class StatusPill extends StatelessWidget {
  /// Creates a status badge from a plain label.
  const StatusPill({
    super.key,
    required this.label,
    this.icon,
    this.accentColor,
    this.isMuted = false,
  });

  /// Short text such as `Your turn` or `Moves 14`.
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Accent supplied by the caller, usually the slot palette accent.
  final Color? accentColor;

  /// True for secondary facts such as the room code or the clock.
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    // 1. Accent defaults to the scheme primary and mutes when asked.
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = isMuted
        ? scheme.onSurfaceVariant
        : (accentColor ?? scheme.primary);

    // 2. Compose the icon and label inside one tinted capsule.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: accent),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            softWrap: false,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
