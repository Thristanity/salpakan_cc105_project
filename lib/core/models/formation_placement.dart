/// MODEL: FormationPlacement
/// One `{ rank, row, col }` entry of the 21-piece setup payload.
/// Used by submit-setup, saved_formations and the formation editor.
library;

import 'piece_rank.dart';

/// A single piece placed on a normalized setup row (0..2).
class FormationPlacement {
  const FormationPlacement({
    required this.rank,
    required this.row,
    required this.col,
  });

  /// Rank placed on this square.
  final PieceRank rank;

  /// Normalized row (0 is the owner's back rank).
  final int row;

  /// Board column 0..8.
  final int col;

  /// Parses `{ rank, row, col }` from jsonb (presets and vault).
  static FormationPlacement? tryParse(Object? json) {
    // 1. The rank must map to a real code from the arbiter roster.
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final PieceRank? rank = PieceRank.fromCode(json['rank']?.toString());
    if (rank == null) {
      return null;
    }

    // 2. Rows and columns must be whole numbers.
    final Object? rawRow = json['row'];
    final Object? rawCol = json['col'];
    if (rawRow is! num || rawCol is! num) {
      return null;
    }

    return FormationPlacement(
      rank: rank,
      row: rawRow.toInt(),
      col: rawCol.toInt(),
    );
  }

  /// Parses a stored placements array, skipping malformed entries.
  static List<FormationPlacement> listFromJson(Object? json) {
    if (json is! List<dynamic>) {
      return <FormationPlacement>[];
    }

    final List<FormationPlacement> placements = <FormationPlacement>[];
    for (final Object? entry in json) {
      final FormationPlacement? placement = tryParse(entry);
      if (placement != null) {
        placements.add(placement);
      }
    }
    return placements;
  }

  /// Serialises back to the exact `{ rank, row, col }` contract.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'rank': rank.code,
        'row': row,
        'col': col,
      };

  /// A copy moved to another row (used for Player B mirroring).
  FormationPlacement copyWithRow(int nextRow) =>
      FormationPlacement(rank: rank, row: nextRow, col: col);

  @override
  bool operator ==(Object other) =>
      other is FormationPlacement &&
      other.rank == rank &&
      other.row == row &&
      other.col == col;

  @override
  int get hashCode => Object.hash(rank, row, col);

  @override
  String toString() => '${rank.code}@($row,$col)';
}
