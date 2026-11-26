/// TEST: SlotColors
/// Verifies the five curated palettes and their automatic rotation.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/slot_colors.dart';
import 'package:salpakan_cc105_project/core/logic/slot_palette.dart';

void main() {
  group('SlotColors', () {
    test('exposes exactly five palettes', () {
      expect(SlotColors.slotCount, 5);
      expect(SlotColors.palettes.length, 5);
    });

    test('gives every slot a distinct surface', () {
      final Set<Color> surfaces = <Color>{};
      for (int index = 0; index < SlotColors.slotCount; index += 1) {
        surfaces.add(SlotColors.forSlot(index).lightSurface);
      }
      expect(surfaces.length, 5);
    });

    test('wraps around without storage', () {
      expect(
        SlotColors.forSlot(5).lightSurface,
        SlotColors.forSlot(0).lightSurface,
      );
      expect(
        SlotColors.forSlot(-1).lightSurface,
        SlotColors.forSlot(4).lightSurface,
      );
    });

    test('returns light and dark values', () {
      final SlotPalette palette = SlotColors.forSlot(2);
      expect(palette.surfaceFor(Brightness.light), palette.lightSurface);
      expect(palette.surfaceFor(Brightness.dark), palette.darkSurface);
      expect(palette.accentFor(Brightness.light), palette.lightAccent);
      expect(palette.accentFor(Brightness.dark), palette.darkAccent);
    });

    test('resolves the palette for a match id', () {
      final Map<String, int> indexes = <String, int>{'m-2': 3};
      expect(
        SlotColors.forMatch(indexes, 'm-2').lightSurface,
        SlotColors.forSlot(3).lightSurface,
      );
      expect(
        SlotColors.forMatch(indexes, 'unknown').lightSurface,
        SlotColors.forSlot(0).lightSurface,
      );
    });
  });
}
