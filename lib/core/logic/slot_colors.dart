/// LOGIC: SlotColors
/// Assigns one of five curated palettes to each open match slot (0..4).
/// Used by the Home match list; no picker and no storage is involved.
library;

import 'package:material_ui/material_ui.dart';

import 'slot_palette.dart';

/// The automatic five-slot colour rotation.
class SlotColors {
  const SlotColors._();

  /// Number of curated palettes (one per open-match slot).
  static const int slotCount = 5;

  /// Sage, sky, sand, rose and lavender pairs, all low-saturation so the
  /// printed ranks stay readable in both brightnesses.
  static const List<SlotPalette> palettes = <SlotPalette>[
    SlotPalette(
      lightSurface: Color(0xFFE7F1E4),
      lightAccent: Color(0xFF3F6B45),
      darkSurface: Color(0xFF1E2A20),
      darkAccent: Color(0xFF9BC7A2),
    ),
    SlotPalette(
      lightSurface: Color(0xFFE4EEF7),
      lightAccent: Color(0xFF2F648F),
      darkSurface: Color(0xFF17242E),
      darkAccent: Color(0xFF8CBCE0),
    ),
    SlotPalette(
      lightSurface: Color(0xFFF7F0DF),
      lightAccent: Color(0xFF8A6520),
      darkSurface: Color(0xFF2A2418),
      darkAccent: Color(0xFFDDBB74),
    ),
    SlotPalette(
      lightSurface: Color(0xFFF8E7EA),
      lightAccent: Color(0xFF9C3B52),
      darkSurface: Color(0xFF2A1B1F),
      darkAccent: Color(0xFFE39AA9),
    ),
    SlotPalette(
      lightSurface: Color(0xFFEEE8F7),
      lightAccent: Color(0xFF56409B),
      darkSurface: Color(0xFF221D2E),
      darkAccent: Color(0xFFB9A6E6),
    ),
  ];

  /// Palette for a slot index; wraps around and never throws.
  static SlotPalette forSlot(int slotIndex) {
    // 1. Keep the index inside 0..4 without needing any storage.
    final int safeIndex = ((slotIndex % slotCount) + slotCount) % slotCount;
    return palettes[safeIndex];
  }

  /// Palette for a match id in the given slot map, or the first slot.
  static SlotPalette forMatch(
    Map<String, int> slotIndexes,
    String matchId,
  ) =>
      forSlot(slotIndexes[matchId] ?? 0);
}
