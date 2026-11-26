/// TEST: FormationDraft
/// Verifies placement, swap, clear and the A/B submit-setup payloads.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/formation_draft.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

void main() {
  group('FormationDraft', () {
    test('starts empty with the full tray', () {
      final FormationDraft draft = FormationDraft();
      expect(draft.placedCount, 0);
      expect(draft.trayRanks.length, 15);
      expect(draft.remainingFor(PieceRank.private), 6);
      expect(draft.remainingFor(PieceRank.spy), 2);
    });

    test('places, swaps and removes pieces', () {
      final FormationDraft draft = FormationDraft();
      expect(draft.place(PieceRank.flag, 0, 4), isTrue);
      expect(draft.place(PieceRank.spy, 1, 0), isTrue);
      expect(draft.rankAt(0, 4), PieceRank.flag);
      expect(draft.remainingFor(PieceRank.flag), 0);

      draft.swap(0, 4, 1, 0);
      expect(draft.rankAt(0, 4), PieceRank.spy);
      expect(draft.rankAt(1, 0), PieceRank.flag);

      expect(draft.removeAt(0, 4), PieceRank.spy);
      expect(draft.isOccupied(0, 4), isFalse);
      expect(draft.placedCount, 1);
    });

    test('rejects squares outside the three home rows', () {
      final FormationDraft draft = FormationDraft();
      expect(draft.place(PieceRank.flag, 3, 0), isFalse);
      expect(draft.place(PieceRank.flag, 0, 9), isFalse);
      expect(draft.rankAt(3, 0), isNull);
    });

    test('clear empties the grid and load replaces it', () {
      final FormationDraft draft = FormationDraft.fromPlacements(
        <FormationPlacement>[
          const FormationPlacement(rank: PieceRank.flag, row: 0, col: 4),
        ],
      );
      expect(draft.placedCount, 1);
      draft.clear();
      expect(draft.placedCount, 0);
      draft.loadPlacements(<FormationPlacement>[
        const FormationPlacement(rank: PieceRank.spy, row: 2, col: 0),
        const FormationPlacement(rank: PieceRank.flag, row: 0, col: 0),
      ]);
      expect(draft.placedCount, 2);
      expect(draft.rankAt(2, 0), PieceRank.spy);
    });

    test('toPlacements keeps the normalized rows', () {
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 4);
      draft.place(PieceRank.spy, 2, 8);
      final List<FormationPlacement> placements = draft.toPlacements();
      expect(placements.length, 2);
      expect(placements.first.row, 0);
      expect(placements.last.col, 8);
    });

    test('Player A sends the raw normalized rows', () {
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 4);
      draft.place(PieceRank.spy, 2, 0);
      final List<FormationPlacement> payload = draft.toSetupPayload(
        MatchSide.sideA,
      );
      expect(payload.length, 2);
      expect(payload[0].row, 0);
      expect(payload[1].row, 2);
    });

    test('Player B mirrors rows so the back rank lands on row 7', () {
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 4);
      draft.place(PieceRank.spy, 1, 0);
      draft.place(PieceRank.private, 2, 8);
      final List<FormationPlacement> payload = draft.toSetupPayload(
        MatchSide.sideB,
      );
      // 1. Local row 0 becomes row 2; the server then adds +5 to reach row 7.
      expect(payload[0].row, 2);
      expect(payload[1].row, 1);
      expect(payload[2].row, 0);

      // 2. Columns never change.
      expect(payload[0].col, 4);
      expect(payload[2].col, 8);
    });

    test('payload JSON uses the backend rank code', () {
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 4);
      final List<Map<String, dynamic>> json = draft.toSetupPayloadJson(
        MatchSide.sideA,
      );
      expect(json.single['rank'], 'FLG');
      expect(json.single['row'], 0);
    });

    test('copy is independent', () {
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 4);
      final FormationDraft copy = draft.copy();
      copy.clear();
      expect(draft.placedCount, 1);
      expect(copy.placedCount, 0);
    });
  });
}
