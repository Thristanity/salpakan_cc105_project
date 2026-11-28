/// ORGANISM: SalpakanBoard
/// Renders the 8x9 play board for one viewer: fog of war, tap selection,
/// legal-target highlights and the last-move arrow overlay.
/// Used by ActiveMatchPanel and FinishedMatchPanel inside BoardTemplate.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/board_orientation.dart';
import '../../core/logic/move_targets.dart';
import '../../core/models/board_cell.dart';
import '../../core/models/board_coordinate.dart';
import '../../core/models/last_move_summary.dart';
import '../../core/models/match_side.dart';
import '../../core/models/piece_rank.dart';
import '../../core/theme/app_theme.dart';
import '../atoms/board_square.dart';
import '../atoms/move_arrow_painter.dart';
import '../atoms/piece_tile.dart';
import 'board_grid.dart';

/// The play board; only the transient tap selection lives inside this widget.
class SalpakanBoard extends StatefulWidget {
  /// Creates the board for one viewer from plain board data.
  const SalpakanBoard({
    super.key,
    required this.board,
    required this.viewer,
    this.isMyTurn = false,
    this.isRevealed = false,
    this.dimmedRows = const <int>{},
    this.lastMove,
    this.onMove,
  });

  /// Key for one square using display coordinates, used by the widget tests.
  static Key cellKey({required int displayRow, required int displayCol}) =>
      Key('board-cell-$displayRow-$displayCol');

  /// Key for the custom-painted move arrow overlay.
  static const Key arrowKey = Key('board-move-arrow');

  /// Eight rows of nine fog-of-war cells, in stored row order.
  final List<List<BoardCell>> board;

  /// Seat of the player looking at the board.
  final MatchSide viewer;

  /// True while the viewer may select a piece and move it.
  final bool isMyTurn;

  /// True for the FINISHED reveal, where every enemy rank is printed.
  final bool isRevealed;

  /// Display rows that stay dimmed and non-tappable (read-only previews).
  final Set<int> dimmedRows;

  /// Public summary of the last move, drawn as a directional arrow.
  final LastMoveSummary? lastMove;

  /// Reports a tapped legal move in stored board coordinates.
  final void Function(BoardCoordinate from, BoardCoordinate to)? onMove;

  @override
  State<SalpakanBoard> createState() => _SalpakanBoardState();
}

/// Local selection state for the board; no match data is stored here.
class _SalpakanBoardState extends State<SalpakanBoard> {
  /// Display coordinate of the piece the viewer selected, if any.
  BoardCoordinate? _selected;

  /// Display coordinates of the squares the selected piece may attack.
  List<BoardCoordinate> _legalTargets = const <BoardCoordinate>[];

  @override
  void didUpdateWidget(covariant SalpakanBoard oldWidget) {
    super.didUpdateWidget(oldWidget);

    // 1. A refreshed board may have moved pieces, so old highlights are stale.
    if (!identical(oldWidget.board, widget.board)) {
      _selected = null;
      _legalTargets = const <BoardCoordinate>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    // 1. Flip the stored rows once so the viewer own back rank is at the bottom.
    final List<List<BoardCell>> display =
        BoardOrientation.rowsForSide<BoardCell>(
          board: widget.board,
          viewer: widget.viewer,
        );

    // 2. The shell owns frame and gutters; this widget only supplies cells.
    return BoardGrid(
      cellBuilder: (int displayRow, int displayCol) =>
          _buildSquare(display, displayRow, displayCol),
      rankLabelBuilder: (int displayRow) => '${_rankFor(displayRow)}',
      overlay: _buildArrowOverlay(),
    );
  }

  /// Printed rank of a display row: the stored row plus one, so the labels
  /// always agree with BoardCoordinate.squareName in the move log.
  int _rankFor(int displayRow) {
    return BoardOrientation.boardRowFor(
          displayRow: displayRow,
          viewer: widget.viewer,
        ) +
        1;
  }

  /// One square: checkerboard tone, highlights and the visible piece face.
  Widget _buildSquare(
    List<List<BoardCell>> display,
    int displayRow,
    int displayCol,
  ) {
    // 1. Read the cell and work out its highlight state.
    final BoardCell cell = _cellAtDisplay(display, displayRow, displayCol);
    final BoardCoordinate displayCoordinate = BoardCoordinate(
      row: displayRow,
      col: displayCol,
    );
    final bool isDimmed = widget.dimmedRows.contains(displayRow);
    final bool isSelected = _selected == displayCoordinate;
    final bool isLegalTarget = _legalTargets.contains(displayCoordinate);

    // 2. Own ranks print an insignia; hidden enemy pieces keep a blank back so
    //    no rank can ever leak. The finished reveal arrives with real ranks.
    final PieceRank? rank = cell.rank;
    Widget? piece;
    if (cell.isOccupied) {
      piece = rank == null
          ? const PieceTile.hidden()
          : PieceTile.faceUp(rank: rank);
    }

    // 3. A dimmed row is never tappable, so previews stay read-only.
    return BoardSquare(
      key: SalpakanBoard.cellKey(
        displayRow: displayRow,
        displayCol: displayCol,
      ),
      isLightSquare: (displayRow + displayCol).isEven,
      isSelected: isSelected,
      isLegalTarget: isLegalTarget,
      isDimmed: isDimmed,
      onTap: isDimmed ? null : () => _handleTap(displayCoordinate, cell),
      child: piece == null
          ? null
          : Padding(padding: const EdgeInsets.all(2), child: piece),
    );
  }

  /// Safe display read that returns an empty square outside the grid.
  BoardCell _cellAtDisplay(
    List<List<BoardCell>> display,
    int displayRow,
    int displayCol,
  ) {
    // 1. Missing rows and columns are treated as empty squares.
    if (displayRow < 0 || displayRow >= display.length) {
      return const BoardCell.empty();
    }
    final List<BoardCell> row = display[displayRow];
    if (displayCol < 0 || displayCol >= row.length) {
      return const BoardCell.empty();
    }
    return row[displayCol];
  }

  /// Handles one tap: select, move or clear the highlight.
  void _handleTap(BoardCoordinate tapped, BoardCell cell) {
    final BoardCoordinate? selected = _selected;

    // 1. Tapping a highlighted neighbour reports the move to the page.
    if (selected != null && _legalTargets.contains(tapped)) {
      final BoardCoordinate from = _toBoardCoordinate(selected);
      final BoardCoordinate to = _toBoardCoordinate(tapped);
      _select(null);
      widget.onMove?.call(from, to);
      return;
    }

    // 2. Tapping one of my own pieces selects it, or clears the selection.
    final bool isMyPiece = cell.isOccupied && cell.belongsTo(widget.viewer);
    if (widget.isMyTurn && isMyPiece) {
      _select(selected == tapped ? null : tapped);
      return;
    }

    // 3. Any other tap simply drops the highlight.
    if (selected != null) {
      _select(null);
    }
  }

  /// Stores the new selection and recomputes its legal neighbours.
  void _select(BoardCoordinate? displayCoordinate) {
    setState(() {
      _selected = displayCoordinate;
      _legalTargets = displayCoordinate == null
          ? const <BoardCoordinate>[]
          : _targetsFrom(displayCoordinate);
    });
  }

  /// The legal neighbours of a display square, expressed in display coordinates.
  List<BoardCoordinate> _targetsFrom(BoardCoordinate displayCoordinate) {
    // 1. Move rules run on stored coordinates, never on display ones.
    final List<BoardCoordinate> boardTargets = MoveTargets.candidateTargets(
      from: _toBoardCoordinate(displayCoordinate),
      board: widget.board,
      viewer: widget.viewer,
    );

    // 2. Convert every target back into the viewer display space.
    final List<BoardCoordinate> displayTargets = <BoardCoordinate>[];
    for (final BoardCoordinate target in boardTargets) {
      displayTargets.add(_toDisplayCoordinate(target));
    }
    return displayTargets;
  }

  /// Converts a display square back into the stored board square.
  BoardCoordinate _toBoardCoordinate(BoardCoordinate display) {
    return BoardCoordinate(
      row: BoardOrientation.boardRowFor(
        displayRow: display.row,
        viewer: widget.viewer,
      ),
      col: BoardOrientation.boardColFor(display.col),
    );
  }

  /// Converts a stored board square into the viewer display square.
  BoardCoordinate _toDisplayCoordinate(BoardCoordinate board) {
    return BoardCoordinate(
      row: BoardOrientation.displayRowFor(
        boardRow: board.row,
        viewer: widget.viewer,
      ),
      col: BoardOrientation.displayColFor(board.col),
    );
  }

  /// The arrow overlay, or null when there is no last move to draw.
  Widget? _buildArrowOverlay() {
    final LastMoveSummary? move = widget.lastMove;

    // 1. No summary, or an off-board square, means nothing to draw.
    if (move == null || !move.from.isOnBoard || !move.to.isOnBoard) {
      return null;
    }

    // 2. The overlay fills the cell area, so its own size gives the cell size.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double cellWidth =
            constraints.maxWidth / BoardOrientation.boardCols;
        final double cellHeight =
            constraints.maxHeight / BoardOrientation.boardRows;
        final BoardCoordinate displayFrom = _toDisplayCoordinate(move.from);
        final BoardCoordinate displayTo = _toDisplayCoordinate(move.to);

        // 3. IgnorePointer keeps the overlay from stealing any tap.
        return IgnorePointer(
          child: CustomPaint(
            key: SalpakanBoard.arrowKey,
            painter: MoveArrowPainter(
              from: _centreOf(displayFrom, cellWidth, cellHeight),
              to: _centreOf(displayTo, cellWidth, cellHeight),
              color: AppTheme.lastMoveHighlight,
            ),
          ),
        );
      },
    );
  }

  /// Pixel centre of one display square inside the measured cell area.
  Offset _centreOf(
    BoardCoordinate displayCoordinate,
    double cellWidth,
    double cellHeight,
  ) {
    return Offset(
      (displayCoordinate.col + 0.5) * cellWidth,
      (displayCoordinate.row + 0.5) * cellHeight,
    );
  }
}
