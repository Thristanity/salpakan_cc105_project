/// CONTROLLER MODEL: LobbyAlert
/// The two in-app notifications LobbyController raises when a match moves.
/// Used by app.dart to show a floating SnackBar with an `Open` action.
library;

/// What kind of lobby transition produced this alert.
enum LobbyAlertType {
  yourTurn('Your turn'),
  matchFinished('Match finished');

  const LobbyAlertType(this.label);

  /// Short label used in the SnackBar and in the debug output.
  final String label;
}

/// One floating notification: which match moved and what to tell the player.
class LobbyAlert {
  /// Creates an alert for one match transition.
  const LobbyAlert({
    required this.matchId,
    required this.message,
    required this.type,
  });

  /// Match the player should open when they tap `Open`.
  final String matchId;

  /// Sentence shown inside the floating SnackBar.
  final String message;

  /// Which transition raised the alert.
  final LobbyAlertType type;

  @override
  String toString() => 'LobbyAlert(${type.name}, $matchId): $message';
}
