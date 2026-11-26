/// MODEL: Profile
/// The public columns of `profiles` that clients may read.
/// Used by the stats strip, the account sheet and the lobby.
library;

/// Public player profile (`fcm_token` is never selectable by clients).
class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
  });

  /// Profile UUID, equal to the auth user id.
  final String id;

  /// Unique 3-20 character handle.
  final String username;

  /// Matches won.
  final int wins;

  /// Matches lost.
  final int losses;

  /// Matches drawn.
  final int draws;

  /// Parses the explicit column list the app is allowed to select.
  factory Profile.fromJson(Map<String, dynamic> json) {
    // 1. Numbers may arrive as int or double; everything else falls back to 0.
    return Profile(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      wins: _asInt(json['wins']),
      losses: _asInt(json['losses']),
      draws: _asInt(json['draws']),
    );
  }

  /// Reads a JSON number as an int, defaulting to zero.
  static int _asInt(Object? value) => value is num ? value.toInt() : 0;

  /// Total completed matches used by the win-rate calculation.
  int get matchesPlayed => wins + losses + draws;

  /// Win rate between 0 and 1 (0 when nothing has been played yet).
  double get winRate => matchesPlayed == 0 ? 0 : wins / matchesPlayed;

  /// Win rate rendered as `72%` for the stats strip.
  String get winRateLabel => '${(winRate * 100).round()}%';

  /// First letter of the username, used by the avatar atom.
  String get initialLetter =>
      username.isEmpty ? '?' : username.substring(0, 1).toUpperCase();

  @override
  bool operator ==(Object other) =>
      other is Profile &&
      other.id == id &&
      other.username == username &&
      other.wins == wins &&
      other.losses == losses &&
      other.draws == draws;

  @override
  int get hashCode => Object.hash(id, username, wins, losses, draws);
}
