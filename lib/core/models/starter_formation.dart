/// MODEL: StarterFormation
/// One of the three built-in presets offered by the FormationEditor.
/// Used by StarterFormations and the Load list in the editor.
library;

import 'formation_placement.dart';

/// A named built-in preset with its 21 normalized placements.
class StarterFormation {
  StarterFormation({
    required this.name,
    required this.description,
    required List<FormationPlacement> placements,
  }) : placements = List<FormationPlacement>.unmodifiable(placements);

  /// Name shown in the Load sheet (`Blitzkrieg`, ...).
  final String name;

  /// One line explanation of the plan behind the layout.
  final String description;

  /// Twenty-one normalized placements (rows 0..2).
  final List<FormationPlacement> placements;

  /// True when the preset carries the full roster.
  bool get isComplete => placements.length == 21;
}
