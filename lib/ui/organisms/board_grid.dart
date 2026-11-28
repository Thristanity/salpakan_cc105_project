/// ORGANISM: BoardGrid
/// Shared 8x9 board shell: dark frame, optional rank/file gutters, cell slots
/// and an overlay slot for the move arrow.
/// Used by SalpakanBoard and FormationEditor so the grid maths lives once.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/board_orientation.dart';
import '../../core/theme/app_theme.dart';

/// Paints the board frame and asks the caller for every cell and rank label.
class BoardGrid extends StatelessWidget {
  /// Creates the shell from a cell builder plus optional labels and overlay.
  const BoardGrid({
    super.key,
    required this.cellBuilder,
    this.rankLabelBuilder,
    this.overlay,
  });

  /// Key for one rank label; only built when [rankLabelBuilder] is supplied.
  static Key rankLabelKey(int displayRow) => Key('board-rank-$displayRow');

  /// Key for one file label; only built when [rankLabelBuilder] is supplied.
  static Key fileLabelKey(int displayCol) => Key('board-file-$displayCol');

  /// Width of the label gutters in logical pixels.
  static const double gutterWidth = 14;

  /// Builds the square that belongs to one display row and column.
  final Widget Function(int displayRow, int displayCol) cellBuilder;

  /// Builds the rank text of a display row; null hides both gutters.
  final String Function(int displayRow)? rankLabelBuilder;

  /// Optional widget painted on top of the cells, normally the move arrow.
  final Widget? overlay;

  /// Shared ink colour and size for both label gutters.
  static const TextStyle _labelStyle = TextStyle(
    fontSize: 9,
    fontWeight: FontWeight.w700,
    color: AppTheme.boardLightSquare,
  );

  @override
  Widget build(BuildContext context) {
    final String Function(int displayRow)? rankLabel = rankLabelBuilder;
    final bool showLabels = rankLabel != null;
    final double gutter = showLabels ? gutterWidth : 0;

    // 1. Measure the width once so every square comes out identical.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double frame = 6;
        final double gridWidth = constraints.maxWidth - (frame * 2) - gutter;
        final double cellSize = gridWidth / BoardOrientation.boardCols;
        final double gridHeight = cellSize * BoardOrientation.boardRows;

        return Container(
          padding: const EdgeInsets.all(frame),
          decoration: BoxDecoration(
            color: AppTheme.boardFrame,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // 2. Optional rank gutter, then the grid and its overlay.
              SizedBox(
                height: gridHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (rankLabel != null)
                      SizedBox(
                        width: gutter,
                        child: Column(
                          children: <Widget>[
                            for (
                              int row = 0;
                              row < BoardOrientation.boardRows;
                              row += 1
                            )
                              Expanded(
                                child: Center(
                                  child: Text(
                                    rankLabel(row),
                                    key: rankLabelKey(row),
                                    style: _labelStyle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(child: _buildCells()),
                  ],
                ),
              ),

              // 3. Optional file labels sit under the grid only.
              if (showLabels)
                SizedBox(
                  height: gutter,
                  child: Row(
                    children: <Widget>[
                      SizedBox(width: gutter),
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            for (
                              int col = 0;
                              col < BoardOrientation.boardCols;
                              col += 1
                            )
                              Expanded(
                                child: Center(
                                  child: Text(
                                    String.fromCharCode(65 + col),
                                    key: fileLabelKey(col),
                                    style: _labelStyle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// The eight by nine grid with the optional overlay on top.
  Widget _buildCells() {
    final Widget? gridOverlay = overlay;

    // 1. StackFit.expand gives the row column a bounded height.
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Column(
          children: <Widget>[
            for (int row = 0; row < BoardOrientation.boardRows; row += 1)
              Expanded(
                child: Row(
                  children: <Widget>[
                    for (
                      int col = 0;
                      col < BoardOrientation.boardCols;
                      col += 1
                    )
                      Expanded(child: cellBuilder(row, col)),
                  ],
                ),
              ),
          ],
        ),

        // 2. Positioned.fill pins the overlay to the cells, not the frame.
        if (gridOverlay != null) Positioned.fill(child: gridOverlay),
      ],
    );
  }
}
