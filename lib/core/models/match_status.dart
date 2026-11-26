/// MODEL: MatchStatus
/// The seven lifecycle statuses stored in `matches.status`.
/// Used by lobby grouping, the match page router and the tests.
library;

/// Lifecycle of one match, from open room to finished game.
enum MatchStatus {
  waitingForOpponent('WAITING_FOR_OPPONENT', 'Waiting for opponent'),
  setup('SETUP', 'Setting up'),
  rps('RPS', 'Rock-Paper-Scissors'),
  chooseFirst('CHOOSE_FIRST', 'Choosing first player'),
  active('ACTIVE', 'In progress'),
  finished('FINISHED', 'Finished'),
  cancelled('CANCELLED', 'Cancelled');

  const MatchStatus(this.wireValue, this.label);

  /// Value stored in `matches.status`.
  final String wireValue;

  /// Short label for cards and headers.
  final String label;

  /// True while the match still occupies one of the five open slots.
  bool get isOpen =>
      this == waitingForOpponent ||
      this == setup ||
      this == rps ||
      this == chooseFirst ||
      this == active;

  /// True when the match belongs in the History tab.
  bool get isHistory => this == finished || this == cancelled;

  /// Parses a stored status, defaulting to `waitingForOpponent` for unknown
  /// values so a new server status never crashes the lobby.
  static MatchStatus fromWireValue(String? value) {
    // 1. Compare against every known wire value.
    for (final MatchStatus status in values) {
      if (status.wireValue == value) {
        return status;
      }
    }

    // 2. Unknown or missing values are treated as a fresh open room.
    return waitingForOpponent;
  }
}
