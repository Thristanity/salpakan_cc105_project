/// LOGIC: FormationValidator
/// Checks a draft against the arbiter 21-piece roster before submission.
/// Used by SetupPage, PresetsPage and the unit tests.
library;

import '../models/formation_placement.dart';
import '../models/formation_validation_result.dart';
import '../models/piece_rank.dart';
import 'formation_draft.dart';

/// Pure validation rules shared by the editor and the submit button.
class FormationValidator {
  const FormationValidator._();

  /// Validates a draft under construction.
  static FormationValidationResult validate(FormationDraft draft) =>
      validatePlacements(draft.toPlacements());

  /// Validates stored placements (presets, starter formations).
  static FormationValidationResult validatePlacements(
    Iterable<FormationPlacement> placements,
  ) {
    // 1. Collect the problems while walking the placements once.
    final List<String> issues = <String>[];
    final List<FormationPlacement> list = placements.toList();
    final Set<String> usedSquares = <String>{};
    final Map<PieceRank, int> usedCounts = <PieceRank, int>{};

    // 2. Every placement must sit inside the three home rows.
    for (int index = 0; index < list.length; index += 1) {
      final FormationPlacement placement = list[index];
      if (placement.row < 0 || placement.row >= FormationDraft.rows) {
        issues.add('Piece ${index + 1} must use a row between 0 and 2.');
      }
      if (placement.col < 0 || placement.col >= FormationDraft.columns) {
        issues.add('Piece ${index + 1} must use a column between 0 and 8.');
      }

      final String square = '${placement.row},${placement.col}';
      if (usedSquares.contains(square)) {
        issues.add(
          'Two pieces share square (${placement.row},${placement.col}).',
        );
      }
      usedSquares.add(square);
      usedCounts[placement.rank] = (usedCounts[placement.rank] ?? 0) + 1;
    }

    // 3. Exactly 21 pieces must be on the board.
    if (list.length != FormationDraft.pieceCount) {
      issues.add(
        'Place all ${FormationDraft.pieceCount} pieces '
        '(you have ${list.length}).',
      );
    }

    // 4. The roster counts must match the arbiter exactly.
    for (final PieceRank rank in PieceRank.values) {
      final int expected = rank.rosterCount;
      final int actual = usedCounts[rank] ?? 0;
      if (expected != actual) {
        issues.add('${rank.label}: expected $expected, placed $actual.');
      }
    }

    return FormationValidationResult(issues: issues);
  }

  /// True when the draft can be submitted.
  static bool isValid(FormationDraft draft) => validate(draft).isValid;
}
