/// MODEL: ChallengePreview
/// A pure, UI-ready view of one open public challenge for the PlaySheet.
/// Built by LobbyController (Milestone 5) from a MatchModel plus usernames.
library;

/// Everything the Public tab needs about one open challenge.
class ChallengePreview {
  const ChallengePreview({
    required this.matchId,
    required this.title,
    required this.creatorName,
    required this.isOwner,
    required this.slotIndex,
  });

  /// Match UUID used by the join and cancel requests.
  final String matchId;

  /// Taunt or title; the page already applied the `<username>'s Challenge`
  /// default, so this string is always safe to print.
  final String title;

  /// Username of the player who posted the challenge.
  final String creatorName;

  /// True when the signed-in player posted it (shows Cancel instead of Join).
  final bool isOwner;

  /// Position in the public list, which rotates the five card palettes.
  final int slotIndex;
}
