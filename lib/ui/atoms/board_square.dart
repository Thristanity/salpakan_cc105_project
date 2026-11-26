/// ATOM: BoardSquare
/// One 8x9 board cell with checkerboard colour, highlights and a label.
/// Used by SalpakanBoard, the FormationEditor and the setup preview.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// A single board cell that only draws the state supplied by its parent.
class BoardSquare extends StatelessWidget {
  /// Creates one square of the board grid.
  const BoardSquare({
    super.key,
    required this.isLightSquare,
    this.label,
    this.isSelected = false,
    this.isLegalTarget = false,
    this.isDimmed = false,
    this.child,
    this.onTap,
  });

  /// True for the light squares of the checkerboard.
  final bool isLightSquare;

  /// Optional coordinate such as D4 printed in the top-left corner.
  final String? label;

  /// True when the selected piece stands on this square.
  final bool isSelected;

  /// True when the selected piece may legally move here.
  final bool isLegalTarget;

  /// True for the opponent home rows that are not interactive.
  final bool isDimmed;

  /// Piece or marker painted on top of the square.
  final Widget? child;

  /// Tap handler; a null handler makes the square non-interactive.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 1. The checkerboard base colour comes from the shared board palette.
    final Color base = isLightSquare
        ? AppTheme.boardLightSquare
        : AppTheme.boardDarkSquare;

    // 2. A selected square is outlined, a legal target gets a green wash.
    final Border? border = isSelected
        ? Border.all(color: AppTheme.selectionOutline, width: 2)
        : null;

    // 3. Layers are painted bottom-up: wash, piece, target dot, scrim, label.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(color: base, border: border),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (isLegalTarget)
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0x443FA45B)),
              ),
            ?child,
            if (isLegalTarget)
              Center(
                child: FractionallySizedBox(
                  widthFactor: 0.3,
                  heightFactor: 0.3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.moveHighlight.withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            if (isDimmed)
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0x66202020)),
              ),
            if (label != null)
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Text(
                    label!,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.boardFrame.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
