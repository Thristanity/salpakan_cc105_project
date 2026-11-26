/// MODEL: RpsPick
/// The three Rock-Paper-Scissors choices stored by the match vault.
/// Used by the setup lock-in dialog and the RPS battle panel.
library;

/// One RPS choice with the uppercase wire value used by the Edge Functions.
enum RpsPick {
  rock('ROCK', 'Rock'),
  paper('PAPER', 'Paper'),
  scissors('SCISSORS', 'Scissors');

  const RpsPick(this.wireValue, this.label);

  /// Value accepted by `submit-setup` and `submit-rps`.
  final String wireValue;

  /// Label shown on the pick grid.
  final String label;

  /// True when this pick defeats the other pick.
  bool winsAgainst(RpsPick other) {
    // 1. Rock beats Scissors, Paper beats Rock, Scissors beats Paper.
    if (this == rock) {
      return other == scissors;
    }
    if (this == paper) {
      return other == rock;
    }
    return other == paper;
  }

  /// Resolves one round: the winning pick, or null for a tie.
  static RpsPick? winnerOf(RpsPick first, RpsPick second) {
    if (first == second) {
      return null;
    }
    return first.winsAgainst(second) ? first : second;
  }

  /// Parses the stored uppercase value, or null when it is not a legal pick.
  static RpsPick? fromWireValue(String? value) {
    for (final RpsPick pick in values) {
      if (pick.wireValue == value) {
        return pick;
      }
    }
    return null;
  }
}
