/// ATOM: PieceTile
/// One face-up piece on parchment, or a blank dark hidden enemy back.
/// Used by board cells, the setup tray and the rules legend.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/piece_rank.dart';
import '../../core/theme/app_theme.dart';
import 'piece_insignia.dart';

/// Renders a single piece: an insignia tile or a masked enemy back.
class PieceTile extends StatelessWidget {
  /// Creates a face-up piece whose insignia and label are visible.
  const PieceTile.faceUp({
    super.key,
    required this.rank,
    this.isSelected = false,
    this.showRankLabel = false,
    this.countBadge,
  }) : isHidden = false;

  /// Creates the blank dark back used for every enemy piece.
  const PieceTile.hidden({super.key})
    : rank = null,
      isSelected = false,
      showRankLabel = false,
      countBadge = null,
      isHidden = true;

  /// Key for the face-up tile body, used by the widget tests.
  static const Key faceUpKey = Key('piece-tile-face-up');

  /// Key for the hidden enemy back body.
  static const Key hiddenKey = Key('piece-tile-hidden');

  /// Key for the remaining-count badge.
  static const Key badgeKey = Key('piece-tile-badge');

  /// Rank to paint; null only for the hidden back.
  final PieceRank? rank;

  /// True for the masked enemy back, which never reveals a rank.
  final bool isHidden;

  /// True when this piece is the currently selected piece.
  final bool isSelected;

  /// True when the rank code such as SGT is printed under the insignia.
  final bool showRankLabel;

  /// Optional remaining pieces badge used by the setup tray.
  final int? countBadge;

  @override
  Widget build(BuildContext context) {
    // 1. Measure the cell first so every size can scale off the shortest side.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = _sideFor(constraints);

        // 2. Hidden enemy pieces get the dark back, everything else the tile.
        if (isHidden) {
          return _buildHiddenBack(context, side);
        }
        return _buildFaceUp(context, side);
      },
    );
  }

  /// Shortest usable side from the incoming constraints.
  double _sideFor(BoxConstraints constraints) {
    // 1. Prefer width, then height, then a safe fallback for unbounded boxes.
    if (constraints.maxWidth.isFinite) {
      return constraints.maxWidth;
    }
    if (constraints.maxHeight.isFinite) {
      return constraints.maxHeight;
    }
    return 48;
  }

  /// Face-up parchment tile with the insignia, label and badge.
  Widget _buildFaceUp(BuildContext context, double side) {
    final PieceRank pieceRank = rank!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 1. Parchment surface and ink stay readable in both brightnesses.
    final Color surface = isDark
        ? const Color(0xFF3A3427)
        : AppTheme.boardLightSquare;
    final Color ink = isDark ? AppTheme.pieceText : const Color(0xFF3A2E1B);
    final double labelSize = (side * 0.2).clamp(7.0, 12.0);

    // 2. Stack the insignia, the optional rank code and the optional badge.
    return Container(
      key: faceUpKey,
      padding: EdgeInsets.all(side * 0.1),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(side * 0.12),
        border: Border.all(
          color: isSelected
              ? AppTheme.selectionOutline
              : ink.withValues(alpha: 0.25),
          width: isSelected ? 2.5 : 1,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(
            painter: PieceInsigniaPainter(rank: pieceRank, color: ink),
          ),
          if (showRankLabel)
            Align(
              alignment: Alignment.bottomCenter,
              child: Text(
                pieceRank.code,
                style: TextStyle(
                  fontSize: labelSize,
                  fontWeight: FontWeight.w700,
                  color: ink.withValues(alpha: 0.8),
                ),
              ),
            ),
          if (countBadge != null)
            Align(
              alignment: Alignment.topRight,
              child: Container(
                key: badgeKey,
                padding: EdgeInsets.all(side * 0.04),
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                child: Text(
                  '$countBadge',
                  style: TextStyle(
                    fontSize: labelSize * 0.9,
                    fontWeight: FontWeight.w700,
                    color: surface,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Blank dark back tile used for every hidden enemy piece.
  Widget _buildHiddenBack(BuildContext context, double side) {
    // 1. Start from the enemy tone and darken it for the dark theme.
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color back = isDark
        ? Color.alphaBlend(
            Colors.black.withValues(alpha: 0.55),
            AppTheme.enemyPieceSurface,
          )
        : AppTheme.enemyPieceSurface;
    final Color outline = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.35),
      back,
    );

    // 2. Only a neutral watermark is drawn, so no rank can ever leak out.
    return Container(
      key: hiddenKey,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(side * 0.12),
        border: Border.all(color: outline, width: 1),
      ),
      child: Icon(
        Icons.military_tech_outlined,
        size: side * 0.42,
        color: outline,
      ),
    );
  }
}
