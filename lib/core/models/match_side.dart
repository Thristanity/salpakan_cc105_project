/// MODEL: MatchSide
/// The two seats of a match (`A` creator, `B` joiner) as stored by Postgres.
/// Used by board views, setup payloads and every "which side am I" check.
library;

/// Identifies which seat of a match a value belongs to.
enum MatchSide {
  sideA('A'),
  sideB('B');

  const MatchSide(this.wireValue);

  /// Value stored in `matches.player_*` and `player_views.board_view`.
  final String wireValue;

  /// The opposite seat.
  MatchSide get opponent => this == sideA ? sideB : sideA;

  /// Readable label used by headers and debug output.
  String get label => this == sideA ? 'Player A' : 'Player B';

  /// Parses `A` / `B`, returning null for anything else.
  static MatchSide? fromWireValue(String? value) {
    // 1. Only the two literal seat codes are meaningful.
    if (value == sideA.wireValue) {
      return sideA;
    }
    if (value == sideB.wireValue) {
      return sideB;
    }

    // 2. Everything else means "not a seat" (for example a hidden rank).
    return null;
  }
}
