/// TEST: BoardCoordinate
/// Verifies parsing, serialising, bounds and 1-square adjacency.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';

void main() {
  group('BoardCoordinate', () {
    test('parses stored row and col numbers', () {
      final BoardCoordinate coordinate = BoardCoordinate.fromJson(
        <String, dynamic>{'row': 3, 'col': 4},
      );
      expect(coordinate.row, 3);
      expect(coordinate.col, 4);
    });

    test('accepts doubles from the jsonb driver', () {
      final BoardCoordinate coordinate = BoardCoordinate.fromJson(
        <String, dynamic>{'row': 2.0, 'col': 7.0},
      );
      expect(coordinate.row, 2);
      expect(coordinate.col, 7);
    });

    test('serialises back to the function payload shape', () {
      expect(
        const BoardCoordinate(row: 1, col: 2).toJson(),
        <String, dynamic>{'row': 1, 'col': 2},
      );
    });

    test('knows when a square is on the board', () {
      expect(const BoardCoordinate(row: 0, col: 0).isOnBoard, isTrue);
      expect(const BoardCoordinate(row: 7, col: 8).isOnBoard, isTrue);
      expect(const BoardCoordinate(row: 8, col: 0).isOnBoard, isFalse);
      expect(const BoardCoordinate(row: 0, col: 9).isOnBoard, isFalse);
      expect(const BoardCoordinate(row: -1, col: 0).isOnBoard, isFalse);
    });

    test('translate moves by the given deltas', () {
      expect(
        const BoardCoordinate(row: 3, col: 3).translate(1, -1),
        const BoardCoordinate(row: 4, col: 2),
      );
    });

    test('only side by side squares are adjacent', () {
      const BoardCoordinate centre = BoardCoordinate(row: 3, col: 3);
      expect(
        centre.isOrthogonallyAdjacentTo(const BoardCoordinate(row: 2, col: 3)),
        isTrue,
      );
      expect(
        centre.isOrthogonallyAdjacentTo(const BoardCoordinate(row: 3, col: 4)),
        isTrue,
      );
      expect(
        centre.isOrthogonallyAdjacentTo(const BoardCoordinate(row: 4, col: 4)),
        isFalse,
      );
      expect(
        centre.isOrthogonallyAdjacentTo(const BoardCoordinate(row: 5, col: 3)),
        isFalse,
      );
      expect(centre.isOrthogonallyAdjacentTo(centre), isFalse);
    });

    test('square names use files A-I and rows 1-8', () {
      expect(const BoardCoordinate(row: 0, col: 0).squareName, 'A1');
      expect(const BoardCoordinate(row: 7, col: 8).squareName, 'I8');
    });

    test('value equality works in collections', () {
      const BoardCoordinate first = BoardCoordinate(row: 2, col: 2);
      const BoardCoordinate second = BoardCoordinate(row: 2, col: 2);
      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });
  });
}
