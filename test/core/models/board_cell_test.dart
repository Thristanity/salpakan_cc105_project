/// TEST: BoardCell
/// Verifies fog-of-war parsing, serialising and seat checks.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/board_cell.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

void main() {
  group('BoardCell', () {
    test('parses an own piece with a known rank', () {
      final BoardCell cell = BoardCell.fromJson(
        <String, dynamic>{'owner': 'A', 'rank': '5G', 'pieceId': 'A-5G-1'},
      );
      expect(cell.isOccupied, isTrue);
      expect(cell.owner, MatchSide.sideA);
      expect(cell.rank, PieceRank.fiveStarGeneral);
      expect(cell.pieceId, 'A-5G-1');
      expect(cell.hasHiddenRank, isFalse);
    });

    test('masks an enemy rank marked UNKNOWN', () {
      final BoardCell cell = BoardCell.fromJson(
        <String, dynamic>{'owner': 'B', 'rank': 'UNKNOWN', 'pieceId': null},
      );
      expect(cell.hasHiddenRank, isTrue);
      expect(cell.rank, isNull);
      expect(cell.pieceId, isNull);
    });

    test('treats null and garbage as an empty square', () {
      expect(BoardCell.fromJson(null).isEmpty, isTrue);
      expect(BoardCell.fromJson('oops').isEmpty, isTrue);
    });

    test('serialises own pieces and empty squares', () {
      final BoardCell cell = BoardCell(
        owner: MatchSide.sideA,
        rank: PieceRank.flag,
        pieceId: 'A-FLG-1',
      );
      expect(cell.toJson(), <String, dynamic>{
        'owner': 'A',
        'rank': 'FLG',
        'pieceId': 'A-FLG-1',
      });
      expect(const BoardCell.empty().toJson(), isNull);
    });

    test('belongsTo compares seats', () {
      final BoardCell cell = BoardCell(
        owner: MatchSide.sideB,
        rank: PieceRank.spy,
        pieceId: 'B-SPY-1',
      );
      expect(cell.belongsTo(MatchSide.sideB), isTrue);
      expect(cell.belongsTo(MatchSide.sideA), isFalse);
    });

    test('value equality compares every field', () {
      expect(const BoardCell.empty(), const BoardCell.empty());
      expect(
        BoardCell(owner: MatchSide.sideA, rank: PieceRank.private),
        BoardCell(owner: MatchSide.sideA, rank: PieceRank.private),
      );
    });
  });
}
