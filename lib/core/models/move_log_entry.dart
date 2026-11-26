/// MODEL: MoveLogEntry
/// One fog-of-war safe row of `moves` shown by the MoveLogSheet.
/// Used by MatchService.fetchMoveLog and the MoveLogSheet organism.
library;

import 'board_coordinate.dart';

/// A single logged move: coordinates and a generic outcome, never a rank.
class MoveLogEntry {
  const MoveLogEntry({
    required this.moveNumber,
    required this.playerId,
    required this.from,
    required this.to,
    required this.outcome,
    this.createdAt,
  });

  /// 1-based move counter shared by both players.
  final int moveNumber;

  /// Profile UUID of the player who moved.
  final String playerId;

  /// Square the piece left.
  final BoardCoordinate from;

  /// Square the piece moved to.
  final BoardCoordinate to;

  /// `MOVED`, `ATTACKER_WINS`, `DEFENDER_WINS` or `SPLIT`.
  final String outcome;

  /// Server timestamp of the move.
  final DateTime? createdAt;

  /// Parses one `moves` row selected with explicit columns.
  factory MoveLogEntry.fromJson(Map<String, dynamic> json) {
    // 1. The two jsonb positions are required by the schema.
    final Object? rawFrom = json['from_pos'];
    final Object? rawTo = json['to_pos'];
    final BoardCoordinate from = rawFrom is Map<String, dynamic>
        ? BoardCoordinate.fromJson(rawFrom)
        : const BoardCoordinate(row: 0, col: 0);
    final BoardCoordinate to = rawTo is Map<String, dynamic>
        ? BoardCoordinate.fromJson(rawTo)
        : const BoardCoordinate(row: 0, col: 0);

    // 2. `move_number` is the ordering key used by the move log sheet.
    final Object? rawNumber = json['move_number'];
    final Object? rawCreatedAt = json['created_at'];

    return MoveLogEntry(
      moveNumber: rawNumber is num ? rawNumber.toInt() : 0,
      playerId: json['player_id']?.toString() ?? '',
      from: from,
      to: to,
      outcome: json['outcome']?.toString() ?? 'MOVED',
      createdAt: rawCreatedAt is String ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }

  /// True when the signed-in player made this move.
  bool wasPlayedBy(String userId) => playerId == userId;

  /// A compact `C3 -> C4` label for the log list.
  String get squaresLabel => '${from.squareName} to ${to.squareName}';
}
