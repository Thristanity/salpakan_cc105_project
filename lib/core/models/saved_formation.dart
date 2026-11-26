/// MODEL: SavedFormation
/// One owner-scoped row of `saved_formations`.
/// Used by PresetService and the formation editor Load list.
library;

import 'formation_placement.dart';

/// A named 21-piece preset owned by one player.
class SavedFormation {
  SavedFormation({
    required this.id,
    required this.userId,
    required this.name,
    required List<FormationPlacement> placements,
    this.createdAt,
  }) : placements = List<FormationPlacement>.unmodifiable(placements);

  /// Maximum length of a preset name enforced by the database.
  static const int maxNameLength = 30;

  /// Preset UUID.
  final String id;

  /// Owner profile UUID.
  final String userId;

  /// Display name (1-30 characters).
  final String name;

  /// Twenty-one normalized placements.
  final List<FormationPlacement> placements;

  /// Creation timestamp.
  final DateTime? createdAt;

  /// Parses a `saved_formations` row.
  factory SavedFormation.fromJson(Map<String, dynamic> json) {
    // 1. Placements are stored as jsonb and may be empty while editing.
    final Object? rawPlacements = json['placements'];

    // 2. Timestamps arrive as ISO strings from Postgres.
    final Object? rawCreatedAt = json['created_at'];

    return SavedFormation(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      placements: FormationPlacement.listFromJson(rawPlacements),
      createdAt: rawCreatedAt is String ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }

  /// True when all 21 pieces are present.
  bool get isComplete => placements.length == 21;

  /// Returns null when the name is acceptable, otherwise the problem to show.
  static String? validateName(String name) {
    // 1. Trim first so trailing spaces neither pass nor fail the length rule.
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return 'Give your preset a name.';
    }
    if (trimmed.length > maxNameLength) {
      return 'Names must be $maxNameLength characters or fewer.';
    }
    return null;
  }
}
