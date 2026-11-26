/// MODEL: PieceRank
/// The fifteen Salpakan ranks with wire code, label and strength.
/// Mirrors arbiter.ts so the roster always matches the server.
library;

/// One of the fifteen ranks, ordered from strongest officer to Flag.
enum PieceRank {
  fiveStarGeneral('5G', '5-Star General', 14),
  fourStarGeneral('4G', '4-Star General', 13),
  threeStarGeneral('3G', '3-Star General', 12),
  twoStarGeneral('2G', '2-Star General', 11),
  oneStarGeneral('1G', '1-Star General', 10),
  colonel('COL', 'Colonel', 9),
  lieutenantColonel('LTC', 'Lieutenant Colonel', 8),
  major('MAJ', 'Major', 7),
  captain('CPT', 'Captain', 6),
  firstLieutenant('1LT', 'First Lieutenant', 5),
  secondLieutenant('2LT', 'Second Lieutenant', 4),
  sergeant('SGT', 'Sergeant', 3),
  private('PVT', 'Private', 2),
  spy('SPY', 'Spy', 0),
  flag('FLG', 'Flag', 0);

  const PieceRank(this.code, this.label, this.strength);

  /// Two-letter code stored by the backend (5G, PVT, FLG, ...).
  final String code;

  /// Human readable name used by the rules cheat sheet.
  final String label;

  /// Officer comparison value; Spy and Flag use explicit rules instead.
  final int strength;

  /// The canonical 21-piece roster for one player, in arbiter order.
  static const List<PieceRank> roster = <PieceRank>[
    fiveStarGeneral,
    fourStarGeneral,
    threeStarGeneral,
    twoStarGeneral,
    oneStarGeneral,
    colonel,
    lieutenantColonel,
    major,
    captain,
    firstLieutenant,
    secondLieutenant,
    sergeant,
    private,
    private,
    private,
    private,
    private,
    private,
    spy,
    spy,
    flag,
  ];

  /// How many of this rank a legal formation carries.
  int get rosterCount {
    // 1. Count the occurrences in the canonical roster instead of duplicating
    //    the numbers, so presets can never drift from the arbiter.
    int count = 0;
    for (final PieceRank rank in roster) {
      if (rank == this) {
        count += 1;
      }
    }
    return count;
  }

  /// Rank counts keyed by rank, used by the formation validator.
  static Map<PieceRank, int> get rosterCounts {
    final Map<PieceRank, int> counts = <PieceRank, int>{};
    for (final PieceRank rank in values) {
      counts[rank] = rank.rosterCount;
    }
    return counts;
  }

  /// Looks up a rank from its backend code, or null when unknown.
  static PieceRank? fromCode(String? code) {
    // 1. A missing code means the fog-of-war hid this piece.
    if (code == null) {
      return null;
    }

    // 2. Compare against the fixed wire codes.
    for (final PieceRank rank in values) {
      if (rank.code == code) {
        return rank;
      }
    }
    return null;
  }

  /// True for ranks the arbiter compares by strength (Sergeant and above).
  bool get isOfficer => this != spy && this != flag && strength >= 3;

  /// True for the Spy, which defeats officers but loses to Privates.
  bool get isSpy => this == spy;

  /// True for the single Flag piece.
  bool get isFlag => this == flag;
}
