/// TEST: StarterFormations
/// Verifies the three built-in presets are complete and legal.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/formation_validator.dart';
import 'package:salpakan_cc105_project/core/logic/starter_formations.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/models/starter_formation.dart';

void main() {
  group('StarterFormations', () {
    test('exposes the three presets in display order', () {
      expect(StarterFormations.all.length, 3);
      expect(StarterFormations.names, <String>[
        'Blitzkrieg',
        'Strongholds',
        'Distributed Defense',
      ]);
    });

    test('every preset is complete and legal', () {
      for (final StarterFormation preset in StarterFormations.all) {
        // 1. Exactly 21 pieces are placed.
        expect(preset.placements.length, 21, reason: preset.name);
        expect(preset.isComplete, isTrue, reason: preset.name);

        // 2. The validator accepts the roster.
        expect(
          FormationValidator.validatePlacements(preset.placements).isValid,
          isTrue,
          reason: preset.name,
        );

        // 3. Rows and columns stay inside the three home rows.
        final Set<String> squares = <String>{};
        int flagCount = 0;
        for (final FormationPlacement placement in preset.placements) {
          expect(placement.row >= 0 && placement.row <= 2, isTrue);
          expect(placement.col >= 0 && placement.col <= 8, isTrue);
          squares.add('${placement.row},${placement.col}');
          if (placement.rank == PieceRank.flag) {
            flagCount += 1;
          }
        }

        // 4. No square is used twice and the Flag appears exactly once.
        expect(squares.length, 21, reason: preset.name);
        expect(flagCount, 1, reason: preset.name);
      }
    });

    test('every preset uses the whole roster', () {
      for (final StarterFormation preset in StarterFormations.all) {
        final Map<PieceRank, int> counts = <PieceRank, int>{};
        for (final FormationPlacement placement in preset.placements) {
          counts[placement.rank] = (counts[placement.rank] ?? 0) + 1;
        }
        expect(counts[PieceRank.private], 6, reason: preset.name);
        expect(counts[PieceRank.spy], 2, reason: preset.name);
        expect(counts[PieceRank.flag], 1, reason: preset.name);
        expect(counts[PieceRank.fiveStarGeneral], 1, reason: preset.name);
      }
    });

    test('looks presets up by name', () {
      expect(StarterFormations.byName('Blitzkrieg')?.name, 'Blitzkrieg');
      expect(
        StarterFormations.byName('Distributed Defense')?.name,
        'Distributed Defense',
      );
      expect(StarterFormations.byName('Nope'), isNull);
    });
  });
}
