/// MODEL: MatchModel
/// One row of `matches` as the Flutter client reads it (explicit columns).
/// Used by the lobby stream, the match page router and the tests.
library;

import 'match_side.dart';
import 'match_status.dart';
import 'rps_pick.dart';

/// Everything the lobby and match pages need from a `matches` row.
class MatchModel {
  const MatchModel({
    required this.id,
    required this.matchType,
    required this.playerA,
    required this.status,
    this.roomCode,
    this.roomName,
    this.playerB,
    this.playerAReady = false,
    this.playerBReady = false,
    this.rpsRound = 1,
    this.rpsAReadyRound = 0,
    this.rpsBReadyRound = 0,
    this.rpsWinnerId,
    this.lastRpsAPick,
    this.lastRpsBPick,
    this.lastRpsRevealRound = 0,
    this.currentTurnId,
    this.turnDeadline,
    this.drawOfferedBy,
    this.winnerId,
    this.winReason,
    this.moveCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// `matches.match_type` value for an invite-code room.
  static const String typeRoom = 'ROOM';

  /// `matches.match_type` value for a public challenge.
  static const String typePublic = 'PUBLIC';

  /// Match UUID.
  final String id;

  /// Six-character invite code for `ROOM` matches.
  final String? roomCode;

  /// Optional 80-character title / taunt.
  final String? roomName;

  /// `ROOM` or `PUBLIC`.
  final String matchType;

  /// Profile UUID of the creator.
  final String playerA;

  /// Profile UUID of the joiner, or null while the room is open.
  final String? playerB;

  /// Current lifecycle status.
  final MatchStatus status;

  /// True when Player A has locked in a formation.
  final bool playerAReady;

  /// True when Player B has locked in a formation.
  final bool playerBReady;

  /// Current Rock-Paper-Scissors round.
  final int rpsRound;

  /// RPS round Player A has already answered.
  final int rpsAReadyRound;

  /// RPS round Player B has already answered.
  final int rpsBReadyRound;

  /// Profile UUID of the RPS winner, or null while undecided.
  final String? rpsWinnerId;

  /// Player A pick from the last reveal, or null when there is none.
  final RpsPick? lastRpsAPick;

  /// Player B pick from the last reveal, or null when there is none.
  final RpsPick? lastRpsBPick;

  /// Round stored in the last reveal (0 when absent).
  final int lastRpsRevealRound;

  /// Profile UUID whose turn it is, or null outside ACTIVE.
  final String? currentTurnId;

  /// 72-hour deadline of the current turn.
  final DateTime? turnDeadline;

  /// Profile UUID that offered a draw, or null.
  final String? drawOfferedBy;

  /// Profile UUID of the winner (null for a draw or unfinished match).
  final String? winnerId;

  /// `FLAG_CAPTURED`, `RESIGN`, `TIMEOUT`, ... once the match is finished.
  final String? winReason;

  /// Total number of moves played.
  final int moveCount;

  /// Creation timestamp.
  final DateTime? createdAt;

  /// Last update timestamp (drives Realtime ordering).
  final DateTime? updatedAt;

  /// Parses a `matches` row selected with the explicit column list.
  factory MatchModel.fromJson(Map<String, dynamic> json) {
    // 1. `last_rps_reveal` is one jsonb object holding both picks.
    final Object? rawReveal = json['last_rps_reveal'];
    RpsPick? aPick;
    RpsPick? bPick;
    int revealRound = 0;
    if (rawReveal is Map<String, dynamic>) {
      aPick = RpsPick.fromWireValue(rawReveal['a_pick']?.toString());
      bPick = RpsPick.fromWireValue(rawReveal['b_pick']?.toString());
      final Object? rawRound = rawReveal['round'];
      revealRound = rawRound is num ? rawRound.toInt() : 0;
    }

    // 2. Timestamps arrive as ISO strings from Postgres.
    final Object? rawDeadline = json['turn_deadline'];
    final Object? rawCreatedAt = json['created_at'];
    final Object? rawUpdatedAt = json['updated_at'];

    // 3. Numbers may arrive as int or double, so every count is normalised.
    return MatchModel(
      id: json['id']?.toString() ?? '',
      roomCode: json['room_code']?.toString(),
      roomName: json['room_name']?.toString(),
      matchType: json['match_type']?.toString() ?? typeRoom,
      playerA: json['player_a']?.toString() ?? '',
      playerB: json['player_b']?.toString(),
      status: MatchStatus.fromWireValue(json['status']?.toString()),
      playerAReady: json['player_a_ready'] == true,
      playerBReady: json['player_b_ready'] == true,
      rpsRound: _asInt(json['rps_round'], fallback: 1),
      rpsAReadyRound: _asInt(json['rps_a_ready_round']),
      rpsBReadyRound: _asInt(json['rps_b_ready_round']),
      rpsWinnerId: json['rps_winner']?.toString(),
      lastRpsAPick: aPick,
      lastRpsBPick: bPick,
      lastRpsRevealRound: revealRound,
      currentTurnId: json['current_turn_id']?.toString(),
      turnDeadline:
          rawDeadline is String ? DateTime.tryParse(rawDeadline) : null,
      drawOfferedBy: json['draw_offered_by']?.toString(),
      winnerId: json['winner_id']?.toString(),
      winReason: json['win_reason']?.toString(),
      moveCount: _asInt(json['move_count']),
      createdAt: rawCreatedAt is String ? DateTime.tryParse(rawCreatedAt) : null,
      updatedAt: rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null,
    );
  }

  /// Reads a JSON number as an int.
  static int _asInt(Object? value, {int fallback = 0}) =>
      value is num ? value.toInt() : fallback;

  /// True for public challenge matches (no invite code).
  bool get isPublic => matchType == typePublic;

  /// True for invite-code rooms.
  bool get isRoom => matchType == typeRoom;

  /// True while this match still uses one of the five open slots.
  bool get isOpen => status.isOpen;

  /// True when the game ended in a draw.
  bool get isDraw => status == MatchStatus.finished && winnerId == null;

  /// True when the signed-in user created this match.
  bool isHost(String userId) => playerA == userId;

  /// True when the signed-in user is one of the two players.
  bool isParticipant(String userId) =>
      playerA == userId || playerB == userId;

  /// Seat of the signed-in user, or null when they are only browsing.
  MatchSide? sideFor(String userId) {
    if (playerA == userId) {
      return MatchSide.sideA;
    }
    if (playerB == userId) {
      return MatchSide.sideB;
    }
    return null;
  }

  /// Profile UUID of the other player, or null when nobody joined yet.
  String? opponentIdFor(String userId) {
    final MatchSide? side = sideFor(userId);
    if (side == null) {
      return null;
    }
    return side == MatchSide.sideA ? playerB : playerA;
  }

  /// True when the signed-in user owns the current turn.
  bool isMyTurn(String userId) =>
      status == MatchStatus.active && currentTurnId == userId;

  /// True when the 72-hour window has already elapsed.
  bool hasExpired(DateTime now) {
    final DateTime? deadline = turnDeadline;
    if (deadline == null) {
      return false;
    }
    return now.isAfter(deadline);
  }

  /// True when a draw offer is waiting for the signed-in user.
  bool hasDrawOfferFor(String userId) {
    final String? offerer = drawOfferedBy;
    return offerer != null && offerer != userId && isParticipant(userId);
  }

  /// Formation ready flag of one seat.
  bool isReady(MatchSide side) =>
      side == MatchSide.sideA ? playerAReady : playerBReady;

  /// RPS round this seat has already answered.
  int readyRoundFor(MatchSide side) =>
      side == MatchSide.sideA ? rpsAReadyRound : rpsBReadyRound;

  /// True when this seat still owes a pick for the current round.
  bool owesRpsPick(MatchSide side) =>
      status == MatchStatus.rps && readyRoundFor(side) < rpsRound;

  /// True when the stored reveal already answers the current round.
  bool get hasCurrentRpsReveal => lastRpsRevealRound == rpsRound;

  /// True when the stored reveal was a tie, so the same round replays.
  bool get isRpsTieReveal =>
      lastRpsRevealRound > 0 &&
      lastRpsAPick != null &&
      lastRpsAPick == lastRpsBPick;

  /// True when the signed-in user won the finished match.
  bool isWinner(String userId) => winnerId == userId;

  @override
  bool operator ==(Object other) =>
      other is MatchModel && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}
