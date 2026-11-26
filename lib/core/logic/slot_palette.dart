/// LOGIC: SlotPalette
/// One curated light/dark colour pair for an open-match card.
/// Used by SlotColors and the LobbyMatchCard molecule (Milestone 3).
library;

import 'package:material_ui/material_ui.dart';

/// Surface and accent colours for one of the five match slots.
class SlotPalette {
  const SlotPalette({
    required this.lightSurface,
    required this.lightAccent,
    required this.darkSurface,
    required this.darkAccent,
  });

  /// Card background in light mode.
  final Color lightSurface;

  /// Accent used for the status pill in light mode.
  final Color lightAccent;

  /// Card background in dark mode.
  final Color darkSurface;

  /// Accent used for the status pill in dark mode.
  final Color darkAccent;

  /// Surface colour for the given brightness.
  Color surfaceFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSurface : lightSurface;

  /// Accent colour for the given brightness.
  Color accentFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkAccent : lightAccent;
}
