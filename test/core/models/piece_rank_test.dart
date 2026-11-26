/// TEST: PieceRank
/// Verifies the fifteen ranks, the 21-piece roster and the strength order.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

void main() {
  group('PieceRank', () {
    test('has fifteen ranks with unique codes', () {
      // 1. The arbiter exposes exactly fifteen rank codes.
      expect(PieceRank.values.length, 15);
      final Set<String> codes = <String>{};
      for (final PieceRank rank in PieceRank.values) {
        codes.add(rank.code);
      }
      expect(codes.length, 15);
    });

    test('roster carries the 21 arbiter pieces', () {
      // 1. Six privates, two spies, one flag and one of each officer.
      expect(PieceRank.roster.length, 21);
      expect(PieceRank.private.rosterCount, 6);
      expect(PieceRank.spy.rosterCount, 2);
      expect(PieceRank.flag.rosterCount, 1);
      expect(PieceRank.fiveStarGeneral.rosterCount, 1);

      // 2. Every rank except private and spy appears exactly once.
      for (final PieceRank rank in PieceRank.values) {
        if (rank == PieceRank.private || rank == PieceRank.spy) {
          continue;
        }
        expect(rank.rosterCount, 1);
      }
    });

    test('roster counts add up to 21', () {
      final Map<PieceRank, int> counts = PieceRank.rosterCounts;
      int total = 0;
      for (final int count in counts.values) {
        total += count;
      }
      expect(total, 21);
    });

    test('fromCode round trips and rejects unknown codes', () {
      // 1. Known codes map back to the same rank.
      for (final PieceRank rank in PieceRank.values) {
        expect(PieceRank.fromCode(rank.code), rank);
      }

      // 2. Unknown and missing codes mean hidden or invalid.
      expect(PieceRank.fromCode('UNKNOWN'), isNull);
      expect(PieceRank.fromCode(null), isNull);
    });

    test('officer, spy and flag flags match the arbiter rules', () {
      expect(PieceRank.sergeant.isOfficer, isTrue);
      expect(PieceRank.fiveStarGeneral.isOfficer, isTrue);
      expect(PieceRank.private.isOfficer, isFalse);
      expect(PieceRank.spy.isOfficer, isFalse);
      expect(PieceRank.flag.isOfficer, isFalse);
      expect(PieceRank.spy.isSpy, isTrue);
      expect(PieceRank.flag.isFlag, isTrue);
    });

    test('strength follows the arbiter rank values', () {
      expect(PieceRank.fiveStarGeneral.strength, 14);
      expect(PieceRank.private.strength, 2);
      expect(PieceRank.spy.strength, 0);
      expect(PieceRank.flag.strength, 0);
      expect(
        PieceRank.colonel.strength,
        greaterThan(PieceRank.major.strength),
      );
    });
  });
}
