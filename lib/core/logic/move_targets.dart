/// LOGIC: Move targets
/// UI-only helpers listing the 1-square orthogonal squares a player may tap.
/// Used by SalpakanBoard highlighting; it never resolves a challenge.
library;

import '../models/board_cell.dart';
import '../models/board_coordinate.dart';
import '../models/match_side.dart';

/// Pure helper for the four neighbouring squares of a piece.
class MoveTargets {
  const MoveTargets._();

  /// The four orthogonal deltas, in reading order: up, right, down, left.
  static const List<List<int>> _deltas = <List<int>>[
    <int>[-1, 0],
    <int>[0, 1],
    <int>[1, 0],
    <int>[0, -1],
  ];

  /// Every on-board square that touches the given square side to side.
  static List<BoardCoordinate> orthogonalNeighbours(BoardCoordinate from) {
    // 1. Start from the tapped square and walk the four deltas.
    final List<BoardCoordinate> neighbours = <BoardCoordinate>[];
    for (final List<int> delta in _deltas) {
      final BoardCoordinate candidate = from.translate(delta[0], delta[1]);
      if (candidate.isOnBoard) {
        neighbours.add(candidate);
      }
    }
    return neighbours;
  }

  /// True when the target is exactly one square up, down, left or right.
  static bool isLegalTarget({
    required BoardCoordinate from,
    required BoardCoordinate to,
  }) {
    // 1. Off-board squares and diagonals are never offered.
    if (!to.isOnBoard) {
      return false;
    }
    return from.isOrthogonallyAdjacentTo(to);
  }

  /// Squares the viewer may tap: adjacent and not holding their own piece.
  static List<BoardCoordinate> candidateTargets({
    required BoardCoordinate from,
    required List<List<BoardCell>> board,
    required MatchSide viewer,
  }) {
    // 1. Walk the four neighbours and drop off-board squares.
    final List<BoardCoordinate> targets = <BoardCoordinate>[];
    for (final BoardCoordinate candidate in orthogonalNeighbours(from)) {
      final BoardCell cell = _cellAt(board, candidate);

      // 2. A square holding one of my own pieces cannot be attacked.
      if (cell.isOccupied && cell.belongsTo(viewer)) {
        continue;
      }
      targets.add(candidate);
    }
    return targets;
  }

  /// Safe board read that returns an empty square outside the grid.
  static BoardCell _cellAt(List<List<BoardCell>> board, BoardCoordinate at) {
    if (at.row < 0 || at.row >= board.length) {
      return const BoardCell.empty();
    }
    final List<BoardCell> row = board[at.row];
    if (at.col < 0 || at.col >= row.length) {
      return const BoardCell.empty();
    }
    return row[at.col];
  }
}
