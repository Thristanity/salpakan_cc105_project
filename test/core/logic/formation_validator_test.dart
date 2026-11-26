/// TEST: FormationValidator
/// Verifies the 21-piece, roster and square rules before submission.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/formation_draft.dart';
import 'package:salpakan_cc105_project/core/logic/formation_validator.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/formation_validation_result.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';

/// Builds a legal formation from the canonical roster, row by row.
List<FormationPlacement> _validPlacements() {
  final List<FormationPlacement> placements = <FormationPlacement>[];
  for (int index = 0; index < PieceRank.roster.length; index += 1) {
    placements.add(
      FormationPlacement(
        rank: PieceRank.roster[index],
        row: index ~/ FormationDraft.columns,
        col: index % FormationDraft.columns,
      ),
    );
  }
  return placements;
}

void main() {
  group('FormationValidator', () {
    test('accepts a full 21-piece formation', () {
      final FormationValidationResult result =
          FormationValidator.validatePlacements(_validPlacements());
      expect(result.isValid, isTrue);
      expect(result.issues, isEmpty);
      expect(result.summary, 'Formation ready.');
      expect(result.firstIssue, isNull);
    });

    test('accepts a draft built from legal placements', () {
      final FormationDraft draft = FormationDraft.fromPlacements(
        _validPlacements(),
      );
      expect(FormationValidator.validate(draft).isValid, isTrue);
      expect(FormationValidator.isValid(draft), isTrue);
    });

    test('rejects an empty formation', () {
      final FormationValidationResult result = FormationValidator.validate(
        FormationDraft(),
      );
      expect(result.isValid, isFalse);
      expect(result.summary, contains('Place all 21 pieces'));
    });

    test('rejects two pieces on one square', () {
      final List<FormationPlacement> placements = _validPlacements();
      placements[1] = placements[0];
      final FormationValidationResult result =
          FormationValidator.validatePlacements(placements);
      expect(result.isValid, isFalse);
      expect(result.summary, contains('Two pieces share square'));
    });

    test('rejects rows outside the three home rows', () {
      final List<FormationPlacement> placements = _validPlacements();
      placements[0] = FormationPlacement(
        rank: placements[0].rank,
        row: 3,
        col: placements[0].col,
      );
      final FormationValidationResult result =
          FormationValidator.validatePlacements(placements);
      expect(result.isValid, isFalse);
      expect(result.summary, contains('row between 0 and 2'));
    });

    test('rejects a roster that does not match the arbiter', () {
      final List<FormationPlacement> placements = <FormationPlacement>[];
      for (int index = 0; index < 21; index += 1) {
        placements.add(
          FormationPlacement(
            rank: PieceRank.private,
            row: index ~/ 9,
            col: index % 9,
          ),
        );
      }
      final FormationValidationResult result =
          FormationValidator.validatePlacements(placements);
      expect(result.isValid, isFalse);
      expect(
        result.issues.any((String issue) => issue.contains('Private')),
        isTrue,
      );
    });
  });
}
