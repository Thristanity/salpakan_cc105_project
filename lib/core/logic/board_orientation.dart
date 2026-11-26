/// LOGIC: Board orientation
/// Maps stored board rows to display rows so a player own pieces sit at the
/// bottom, while files A-I always run left to right.
/// Used by SalpakanBoard, FormationEditor and the unit tests.
library;

import '../models/board_coordinate.dart';
import '../models/match_side.dart';

/// Pure row/column mapping helpers for every board the UI paints.
class BoardOrientation {
  const BoardOrientation._();

  /// Number of playable rows (8).
  static const int boardRows = BoardCoordinate.boardRows;

  /// Number of playable columns (9).
  static const int boardCols = BoardCoordinate.boardCols;

  /// Back rank of each seat: A owns row 0, B owns row 7.
  static int backRankRow(MatchSide side) =>
      side == MatchSide.sideA ? 0 : boardRows - 1;

  /// Converts a stored row into the display row for the given viewer.
  static int displayRowFor({
    required int boardRow,
    required MatchSide viewer,
  }) {
    // 1. Player A home rows are stored at the top, so they are flipped.
    if (viewer == MatchSide.sideA) {
      return boardRows - 1 - boardRow;
    }

    // 2. Player B home rows are already at the bottom of the board.
    return boardRow;
  }

  /// Converts a display row back into the stored row.
  static int boardRowFor({
    required int displayRow,
    required MatchSide viewer,
  }) {
    // 1. The flip is symmetric, so the same formula reverses it.
    return displayRowFor(boardRow: displayRow, viewer: viewer);
  }

  /// Columns never flip: file A is always the left-most display column.
  static int displayColFor(int boardCol) => boardCol;

  /// Converts a display column back to the stored column.
  static int boardColFor(int displayCol) => displayCol;

  /// Editor rows use the same bottom-up view, so local row 0 (the back rank)
  /// is painted on display row 7.
  static int editorDisplayRow(int localRow) => boardRows - 1 - localRow;

  /// Converts an editor display row back to the local draft row.
  static int editorLocalRow(int displayRow) => boardRows - 1 - displayRow;

  /// Display rows that hold the viewer three home rows, bottom row first.
  static List<int> ownHomeDisplayRows() => <int>[
        boardRows - 1,
        boardRows - 2,
        boardRows - 3,
      ];

  /// Returns the board re-ordered for the viewer (rows only, never columns).
  static List<List<T>> rowsForSide<T>({
    required List<List<T>> board,
    required MatchSide viewer,
  }) {
    // 1. Player B already sees the stored row order.
    if (viewer == MatchSide.sideB) {
      return board;
    }

    // 2. Player A needs the rows reversed so its back rank is at the bottom.
    final List<List<T>> flipped = <List<T>>[];
    for (final List<T> row in board.reversed) {
      flipped.add(row);
    }
    return flipped;
  }

  /// Reads a cell using display coordinates.
  static T cellAtDisplay<T>({
    required List<List<T>> board,
    required MatchSide viewer,
    required int displayRow,
    required int displayCol,
  }) {
    // 1. Convert the display row back into the stored row.
    final int boardRow = boardRowFor(
      displayRow: displayRow,
      viewer: viewer,
    );
    return board[boardRow][displayCol];
  }
}
