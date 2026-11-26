/// MODEL: LastMoveSummary
/// The public `player_views.last_move_summary` payload for the move banner.
/// Used by the board template and the LastMoveBanner molecule.
library;

import 'board_coordinate.dart';

/// Public summary of the most recent move (never contains piece ranks).
class LastMoveSummary {
  const LastMoveSummary({
    required this.from,
    required this.to,
    required this.outcome,
    required this.movedBy,
  });

  /// Square the piece left.
  final BoardCoordinate from;

  /// Square the piece moved to.
  final BoardCoordinate to;

  /// Generic outcome code (`MOVED`, `ATTACKER_WINS`, `DEFENDER_WINS`, `SPLIT`).
  final String outcome;

  /// Profile UUID of the player who moved.
  final String movedBy;

  /// Parses `{ from, to, outcome, moved_by }`.
  factory LastMoveSummary.fromJson(Map<String, dynamic> json) {
    // 1. Both positions are nested jsonb objects.
    final Object? rawFrom = json['from'];
    final Object? rawTo = json['to'];
    final BoardCoordinate from = rawFrom is Map<String, dynamic>
        ? BoardCoordinate.fromJson(rawFrom)
        : const BoardCoordinate(row: 0, col: 0);
    final BoardCoordinate to = rawTo is Map<String, dynamic>
        ? BoardCoordinate.fromJson(rawTo)
        : const BoardCoordinate(row: 0, col: 0);

    // 2. The remaining fields are plain text columns.
    return LastMoveSummary(
      from: from,
      to: to,
      outcome: json['outcome']?.toString() ?? '',
      movedBy: json['moved_by']?.toString() ?? '',
    );
  }

  /// Serialises back to the stored shape (used by tests and fake payloads).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'from': from.toJson(),
        'to': to.toJson(),
        'outcome': outcome,
        'moved_by': movedBy,
      };

  /// True when the signed-in player made this move.
  bool wasMovedBy(String userId) => movedBy == userId;
}
