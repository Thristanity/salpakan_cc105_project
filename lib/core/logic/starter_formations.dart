/// LOGIC: StarterFormations
/// The three validated built-in presets offered by the formation editor.
/// Used by FormationEditor and the unit tests.
library;

import '../models/formation_placement.dart';
import '../models/piece_rank.dart';
import '../models/starter_formation.dart';

/// Built-in presets: Blitzkrieg, Strongholds and Distributed Defense.
class StarterFormations {
  const StarterFormations._();

  /// All presets in the order the Load sheet shows them.
  static final List<StarterFormation> all = <StarterFormation>[
    _blitzkrieg(),
    _strongholds(),
    _distributedDefense(),
  ];

  /// Looks a preset up by name, or null when it is missing.
  static StarterFormation? byName(String name) {
    for (final StarterFormation preset in all) {
      if (preset.name == name) {
        return preset;
      }
    }
    return null;
  }

  /// The three preset names, used by the Load sheet labels.
  static List<String> get names {
    final List<String> labels = <String>[];
    for (final StarterFormation preset in all) {
      labels.add(preset.name);
    }
    return labels;
  }

  /// Builds placements for one row, skipping empty columns.
  static List<FormationPlacement> _row(int row, List<PieceRank?> ranks) {
    final List<FormationPlacement> placements = <FormationPlacement>[];
    for (int col = 0; col < ranks.length; col += 1) {
      final PieceRank? rank = ranks[col];
      if (rank == null) {
        continue;
      }
      placements.add(FormationPlacement(rank: rank, row: row, col: col));
    }
    return placements;
  }

  /// Builds placements for every row, top row first.
  static List<FormationPlacement> _rows(List<List<PieceRank?>> rows) {
    final List<FormationPlacement> placements = <FormationPlacement>[];
    for (int row = 0; row < rows.length; row += 1) {
      placements.addAll(_row(row, rows[row]));
    }
    return placements;
  }

  /// Blitzkrieg: nine officers on the front line, spies flanking the Flag.
  static StarterFormation _blitzkrieg() => StarterFormation(
        name: 'Blitzkrieg',
        description:
            'Every general pushes forward while the Flag hides behind spies.',
        placements: _rows(<List<PieceRank?>>[
          const <PieceRank?>[
            PieceRank.spy,
            null,
            null,
            null,
            PieceRank.flag,
            null,
            null,
            null,
            PieceRank.spy,
          ],
          const <PieceRank?>[
            PieceRank.firstLieutenant,
            PieceRank.secondLieutenant,
            PieceRank.sergeant,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
          ],
          const <PieceRank?>[
            PieceRank.fiveStarGeneral,
            PieceRank.fourStarGeneral,
            PieceRank.threeStarGeneral,
            PieceRank.twoStarGeneral,
            PieceRank.oneStarGeneral,
            PieceRank.colonel,
            PieceRank.lieutenantColonel,
            PieceRank.major,
            PieceRank.captain,
          ],
        ]),
      );

  /// Strongholds: the generals and the Flag dug in behind a small shield.
  static StarterFormation _strongholds() => StarterFormation(
        name: 'Strongholds',
        description:
            'Generals wall off the Flag while a spy screen holds the front.',
        placements: _rows(<List<PieceRank?>>[
          const <PieceRank?>[
            PieceRank.fiveStarGeneral,
            PieceRank.fourStarGeneral,
            PieceRank.threeStarGeneral,
            PieceRank.twoStarGeneral,
            PieceRank.flag,
            PieceRank.oneStarGeneral,
            PieceRank.colonel,
            PieceRank.lieutenantColonel,
            PieceRank.major,
          ],
          const <PieceRank?>[
            null,
            null,
            null,
            PieceRank.captain,
            PieceRank.firstLieutenant,
            PieceRank.secondLieutenant,
            null,
            null,
            null,
          ],
          const <PieceRank?>[
            PieceRank.spy,
            PieceRank.spy,
            PieceRank.sergeant,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
          ],
        ]),
      );

  /// Distributed Defense: strength spread across all three rows.
  static StarterFormation _distributedDefense() => StarterFormation(
        name: 'Distributed Defense',
        description:
            'Five leaders guard the back rank while the front absorbs attacks.',
        placements: _rows(<List<PieceRank?>>[
          const <PieceRank?>[
            PieceRank.fiveStarGeneral,
            null,
            PieceRank.fourStarGeneral,
            null,
            PieceRank.flag,
            null,
            PieceRank.threeStarGeneral,
            null,
            PieceRank.twoStarGeneral,
          ],
          const <PieceRank?>[
            PieceRank.oneStarGeneral,
            PieceRank.colonel,
            PieceRank.lieutenantColonel,
            PieceRank.major,
            PieceRank.captain,
            PieceRank.firstLieutenant,
            PieceRank.secondLieutenant,
            null,
            null,
          ],
          const <PieceRank?>[
            PieceRank.sergeant,
            PieceRank.spy,
            PieceRank.spy,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
            PieceRank.private,
          ],
        ]),
      );
}
