/// MODEL: BoardCoordinate
/// One square on the 8-row by 9-column Salpakan board.
/// Used by move payloads, the move log and the board widgets.
library;

/// Immutable row/column pair with value equality.
class BoardCoordinate {
  const BoardCoordinate({required this.row, required this.col});

  /// Number of playable rows on the board.
  static const int boardRows = 8;

  /// Number of playable columns (files A to I).
  static const int boardCols = 9;

  /// Zero-based row from the backend board (0 is Player A back rank).
  final int row;

  /// Zero-based column, identical in both players views.
  final int col;

  /// Parses the stored row/col object from the move log.
  factory BoardCoordinate.fromJson(Map<String, dynamic> json) {
    // 1. JSON numbers may arrive as int or double depending on the driver.
    final Object? rawRow = json['row'];
    final Object? rawCol = json['col'];
    final int row = rawRow is num ? rawRow.toInt() : 0;
    final int col = rawCol is num ? rawCol.toInt() : 0;

    // 2. Coordinates are immutable, so the parsed values are copied in.
    return BoardCoordinate(row: row, col: col);
  }

  /// Serialises back to the row/col shape the functions expect.
  Map<String, dynamic> toJson() => <String, dynamic>{'row': row, 'col': col};

  /// True when the square exists on the board.
  bool get isOnBoard =>
      row >= 0 && row < boardRows && col >= 0 && col < boardCols;

  /// A copy shifted by the given deltas (used for neighbour checks).
  BoardCoordinate translate(int rowDelta, int colDelta) =>
      BoardCoordinate(row: row + rowDelta, col: col + colDelta);

  /// True when the two squares touch side to side (never diagonally).
  bool isOrthogonallyAdjacentTo(BoardCoordinate other) {
    // 1. Exactly one axis may differ, and only by a single square.
    final int rowDistance = (row - other.row).abs();
    final int colDistance = (col - other.col).abs();
    return (rowDistance + colDistance) == 1;
  }

  /// Human readable name such as D4 for files A-I and rows 1-8.
  String get squareName {
    // 1. Files run left to right, rows are numbered from the stored top row.
    final String file = String.fromCharCode(65 + col);
    return '$file${row + 1}';
  }

  @override
  bool operator ==(Object other) =>
      other is BoardCoordinate && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'BoardCoordinate($row, $col)';
}
