/// THEME: AppTheme
/// Light and dark Material themes plus the high-contrast board palette.
/// Used by main.dart and every board and editor widget.
library;

import 'package:material_ui/material_ui.dart';

import '../config/app_identity.dart';

/// Central colour and ThemeData definitions for Salpakan!.
class AppTheme {
  const AppTheme._();

  /// Deep army green used as the Material seed colour.
  static const Color seedColor = Color(0xFF2E5D3A);

  /// Brass accent used for highlights and the app bar title.
  static const Color brass = Color(0xFFC8A24A);

  /// Board frame painted behind the squares.
  static const Color boardFrame = Color(0xFF2B3A2C);

  /// Light square of the 8x9 board.
  static const Color boardLightSquare = Color(0xFFE9E2CD);

  /// Dark square of the 8x9 board.
  static const Color boardDarkSquare = Color(0xFFC6BC9B);

  /// Surface of the viewer own pieces.
  static const Color ownPieceSurface = Color(0xFF2E5D3A);

  /// Surface of the opponent pieces, whose ranks stay hidden.
  static const Color enemyPieceSurface = Color(0xFF7A3B3B);

  /// Text colour painted on top of a piece.
  static const Color pieceText = Color(0xFFFDFBF3);

  /// Outline for the selected piece.
  static const Color selectionOutline = Color(0xFF1E88E5);

  /// Fill for the green 1-square move highlights.
  static const Color moveHighlight = Color(0xFF3FA45B);

  /// Outline for the last move arrow and banner.
  static const Color lastMoveHighlight = Color(0xFFD9A33C);

  /// Light theme used by default.
  static ThemeData light() {
    // 1. Build a clean, high-contrast scheme from the army green seed.
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );

    // 2. Warm parchment background keeps the painted pieces readable.
    return _base(scheme).copyWith(
      scaffoldBackgroundColor: const Color(0xFFF7F4EC),
    );
  }

  /// Dark theme for night play.
  static ThemeData dark() {
    // 1. Reuse the same seed so both themes feel related.
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.dark,
    );

    // 2. A near-black background keeps the brass accents readable.
    return _base(scheme).copyWith(
      scaffoldBackgroundColor: const Color(0xFF12160F),
    );
  }

  /// Shared component styling for both brightnesses.
  static ThemeData _base(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  /// Title used by MaterialApp so the identity lives in one place.
  static String get appTitle => AppIdentity.appName;
}
