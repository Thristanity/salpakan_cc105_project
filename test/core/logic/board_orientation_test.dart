/// TEST: BoardOrientation
/// Verifies the display flips that keep own pieces at the bottom.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/board_orientation.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';

void main() {
  group('BoardOrientation', () {
    test('flips stored rows for Player A so its back rank is at the bottom', () {
      // 1. Row 0 is the A back rank and must land on display row 7.
      expect(
        BoardOrientation.displayRowFor(boardRow: 0, viewer: MatchSide.sideA),
        7,
      );
      expect(
        BoardOrientation.displayRowFor(boardRow: 7, viewer: MatchSide.sideA),
        0,
      );
      expect(
        BoardOrientation.displayRowFor(boardRow: 2, viewer: MatchSide.sideA),
        5,
      );
    });

    test('keeps stored rows for Player B', () {
      expect(
        BoardOrientation.displayRowFor(boardRow: 0, viewer: MatchSide.sideB),
        0,
      );
      expect(
        BoardOrientation.displayRowFor(boardRow: 5, viewer: MatchSide.sideB),
        5,
      );
      expect(
        BoardOrientation.displayRowFor(boardRow: 7, viewer: MatchSide.sideB),
        7,
      );
    });

    test('maps display rows back to stored rows', () {
      expect(
        BoardOrientation.boardRowFor(displayRow: 7, viewer: MatchSide.sideA),
        0,
      );
      expect(
        BoardOrientation.boardRowFor(displayRow: 3, viewer: MatchSide.sideB),
        3,
      );
    });

    test('never flips files', () {
      expect(BoardOrientation.displayColFor(0), 0);
      expect(BoardOrientation.displayColFor(8), 8);
      expect(BoardOrientation.boardColFor(4), 4);
    });

    test('puts the editor back rank on display row 7', () {
      expect(BoardOrientation.editorDisplayRow(0), 7);
      expect(BoardOrientation.editorDisplayRow(1), 6);
      expect(BoardOrientation.editorDisplayRow(2), 5);
      expect(BoardOrientation.editorLocalRow(7), 0);
      expect(BoardOrientation.ownHomeDisplayRows(), <int>[7, 6, 5]);
    });

    test('reports the back rank of each seat', () {
      expect(BoardOrientation.backRankRow(MatchSide.sideA), 0);
      expect(BoardOrientation.backRankRow(MatchSide.sideB), 7);
    });

    test('reverses rows for Player A only', () {
      final List<List<String>> board = <List<String>>[
        <String>['r0'],
        <String>['r1'],
        <String>['r2'],
      ];
      final List<List<String>> flipped = BoardOrientation.rowsForSide<String>(
        board: board,
        viewer: MatchSide.sideA,
      );
      expect(flipped.first.first, 'r2');
      expect(flipped.last.first, 'r0');
      expect(
        BoardOrientation.rowsForSide<String>(
          board: board,
          viewer: MatchSide.sideB,
        ).first.first,
        'r0',
      );
    });

    test('reads cells with display coordinates', () {
      final List<List<String>> board = <List<String>>[
        <String>['a', 'b'],
        <String>['c', 'd'],
      ];
      expect(
        BoardOrientation.cellAtDisplay<String>(
          board: board,
          viewer: MatchSide.sideB,
          displayRow: 0,
          displayCol: 1,
        ),
        'b',
      );
    });
  });
}
