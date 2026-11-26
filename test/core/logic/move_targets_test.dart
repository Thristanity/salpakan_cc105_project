/// TEST: MoveTargets
/// Verifies the 1-square orthogonal candidate squares used by the board.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/move_targets.dart';
import 'package:salpakan_cc105_project/core/models/board_cell.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

/// Builds an empty 8 row by 9 column board.
List<List<BoardCell>> _emptyBoard() {
  final List<List<BoardCell>> board = <List<BoardCell>>[];
  for (int row = 0; row < BoardCoordinate.boardRows; row += 1) {
    board.add(List<BoardCell>.filled(BoardCoordinate.boardCols, const BoardCell.empty()));
  }
  return board;
}

void main() {
  group('MoveTargets', () {
    test('finds the four neighbours of a centre square', () {
      final List<BoardCoordinate> neighbours = MoveTargets.orthogonalNeighbours(
        const BoardCoordinate(row: 3, col: 3),
      );
      expect(neighbours.length, 4);
      expect(neighbours.contains(const BoardCoordinate(row: 2, col: 3)), isTrue);
      expect(neighbours.contains(const BoardCoordinate(row: 4, col: 3)), isTrue);
      expect(neighbours.contains(const BoardCoordinate(row: 3, col: 2)), isTrue);
      expect(neighbours.contains(const BoardCoordinate(row: 3, col: 4)), isTrue);
    });

    test('drops neighbours outside the board', () {
      final List<BoardCoordinate> corner = MoveTargets.orthogonalNeighbours(
        const BoardCoordinate(row: 0, col: 0),
      );
      expect(corner.length, 2);
      expect(corner.contains(const BoardCoordinate(row: 0, col: -1)), isFalse);
      expect(corner.contains(const BoardCoordinate(row: -1, col: 0)), isFalse);
    });

    test('accepts one square and rejects everything else', () {
      const BoardCoordinate from = BoardCoordinate(row: 3, col: 3);
      expect(
        MoveTargets.isLegalTarget(from: from, to: const BoardCoordinate(row: 2, col: 3)),
        isTrue,
      );
      expect(
        MoveTargets.isLegalTarget(from: from, to: const BoardCoordinate(row: 4, col: 4)),
        isFalse,
      );
      expect(
        MoveTargets.isLegalTarget(from: from, to: const BoardCoordinate(row: 5, col: 3)),
        isFalse,
      );
      expect(
        MoveTargets.isLegalTarget(from: from, to: const BoardCoordinate(row: -1, col: 3)),
        isFalse,
      );
    });

    test('excludes squares holding my own piece', () {
      final List<List<BoardCell>> board = _emptyBoard();
      board[2][3] = BoardCell(
        owner: MatchSide.sideA,
        rank: PieceRank.private,
        pieceId: 'A-PVT-1',
      );
      board[3][4] = BoardCell(
        owner: MatchSide.sideB,
        rank: null,
        pieceId: null,
      );
      final List<BoardCoordinate> targets = MoveTargets.candidateTargets(
        from: const BoardCoordinate(row: 3, col: 3),
        board: board,
        viewer: MatchSide.sideA,
      );
      expect(targets.length, 3);
      expect(targets.contains(const BoardCoordinate(row: 2, col: 3)), isFalse);
      expect(targets.contains(const BoardCoordinate(row: 3, col: 4)), isTrue);
    });

    test('returns every neighbour on an empty board', () {
      final List<BoardCoordinate> targets = MoveTargets.candidateTargets(
        from: const BoardCoordinate(row: 7, col: 8),
        board: _emptyBoard(),
        viewer: MatchSide.sideB,
      );
      expect(targets.length, 2);
    });
  });
}
