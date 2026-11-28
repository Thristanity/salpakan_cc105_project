/// TEST: FormationDraft
/// Verifies placement, swap, clear, randomize and the A/B payloads.
/// Runs as part of flutter test.
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/formation_draft.dart';
import 'package:salpakan_cc105_project/core/logic/formation_validator.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

/// Collects the occupied squares as `row,col` strings for set comparisons.
Set<String> _occupiedSquares(FormationDraft draft) {
  final Set<String> squares = <String>{};
  for (int row = 0; row < FormationDraft.rows; row += 1) {
    for (int col = 0; col < FormationDraft.columns; col += 1) {
      if (draft.isOccupied(row, col)) {
        squares.add('$row,$col');
      }
    }
  }
  return squares;
}

/// Counts the home squares that hold no piece (six in a legal formation).
int _emptySquareCount(FormationDraft draft) =>
    (FormationDraft.rows * FormationDraft.columns) -
    _occupiedSquares(draft).length;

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

    test('randomize deals the roster onto 21 of the 27 home squares', () {
      final FormationDraft draft = FormationDraft();
      draft.randomize(Random(7));

      // 1. Every piece is placed once, on its own square.
      expect(draft.placedCount, FormationDraft.pieceCount);
      expect(_occupiedSquares(draft).length, FormationDraft.pieceCount);
      expect(_emptySquareCount(draft), 6);

      // 2. A shuffled layout still passes the arbiter validator.
      expect(FormationValidator.validate(draft).isValid, isTrue);
    });

    test('randomize moves the six empty squares between different seeds', () {
      final FormationDraft first = FormationDraft()..randomize(Random(1));
      final FormationDraft second = FormationDraft()..randomize(Random(2));

      // 1. A different seed must choose a different set of occupied squares.
      expect(_occupiedSquares(first), isNot(equals(_occupiedSquares(second))));
      expect(_emptySquareCount(first), 6);
      expect(_emptySquareCount(second), 6);

      // 2. Both draws stay legal, so random holes never break a match.
      expect(FormationValidator.validate(first).isValid, isTrue);
      expect(FormationValidator.validate(second).isValid, isTrue);
    });

    test('two randomize calls on one draft differ', () {
      final FormationDraft draft = FormationDraft();
      final Random random = Random(42);

      // 1. The first draw deals one layout.
      draft.randomize(random);
      final Set<String> firstDraw = _occupiedSquares(draft);

      // 2. The second draw reuses the same source and still moves the holes.
      draft.randomize(random);
      final Set<String> secondDraw = _occupiedSquares(draft);

      expect(firstDraw.length, FormationDraft.pieceCount);
      expect(secondDraw.length, FormationDraft.pieceCount);
      expect(secondDraw, isNot(equals(firstDraw)));
      expect(FormationValidator.validate(draft).isValid, isTrue);
    });
  });
}
