/// ATOM: UserAvatar
/// Circular initial-letter avatar with no image or network loading.
/// Used by the lobby cards, the public challenges and the app bar.
library;

import 'package:material_ui/material_ui.dart';

/// A deterministic coloured circle showing one uppercase letter.
class UserAvatar extends StatelessWidget {
  /// Creates an avatar from the player name initial.
  const UserAvatar({
    super.key,
    required this.initial,
    this.size = 40,
    this.accentColor,
    this.semanticLabel,
  });

  /// First letter of the username, or `?` when it is unknown.
  final String initial;

  /// Diameter of the circle in logical pixels.
  final double size;

  /// Optional accent; otherwise a stable colour is derived from the letter.
  final Color? accentColor;

  /// Optional accessibility label, usually the full username.
  final String? semanticLabel;

  /// Curated accents so the same name keeps the same avatar colour.
  static const List<Color> _accents = <Color>[
    Color(0xFF3F6B45),
    Color(0xFF2F648F),
    Color(0xFF8A6520),
    Color(0xFF9C3B52),
    Color(0xFF56409B),
  ];

  @override
  Widget build(BuildContext context) {
    // 1. Normalise the input to exactly one uppercase letter.
    final String trimmed = initial.trim();
    final String letter = trimmed.isEmpty
        ? '?'
        : trimmed.substring(0, 1).toUpperCase();

    // 2. Pick an accent that never changes for the same initial.
    final Color accent =
        accentColor ?? _accents[letter.codeUnitAt(0) % _accents.length];

    // 3. Draw the circle with a soft tint, a border and the letter.
    return Semantics(
      label: semanticLabel ?? 'Avatar for $letter',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.16),
          shape: BoxShape.circle,
          border: Border.all(color: accent.withValues(alpha: 0.5)),
        ),
        child: Text(
          letter,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
      ),
    );
  }
}
