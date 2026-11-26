/// MODEL: PlayerView
/// One row of `player_views`: the viewer fog-of-war board and counters.
/// Used by MatchPage through the MatchService realtime stream.
library;

import 'board_cell.dart';
import 'board_coordinate.dart';
import 'captured_piece.dart';
import 'last_move_summary.dart';

/// Everything one player is allowed to see about a match.
class PlayerView {
  PlayerView({
    required this.matchId,
    required this.playerId,
    required List<List<BoardCell>> boardView,
    this.lastMoveSummary,
    List<CapturedPiece>? capturedOwn,
    this.capturedEnemyCount = 0,
    this.updatedAt,
  })  : boardView = _copyBoard(boardView),
        capturedOwn = capturedOwn ?? <CapturedPiece>[];

  /// Match this view belongs to.
  final String matchId;

  /// Profile UUID of the viewer.
  final String playerId;

  /// Eight rows of nine cells, in backend row order.
  final List<List<BoardCell>> boardView;

  /// Summary of the most recent move, or null before move one.
  final LastMoveSummary? lastMoveSummary;

  /// The viewer own pieces that were eliminated.
  final List<CapturedPiece> capturedOwn;

  /// How many enemy pieces the viewer has eliminated.
  final int capturedEnemyCount;

  /// Last time the server refreshed this view.
  final DateTime? updatedAt;

  /// Copies the board rows so callers cannot mutate a parsed view.
  static List<List<BoardCell>> _copyBoard(List<List<BoardCell>> board) {
    final List<List<BoardCell>> copy = <List<BoardCell>>[];
    for (final List<BoardCell> row in board) {
      copy.add(List<BoardCell>.unmodifiable(row));
    }
    return List<List<BoardCell>>.unmodifiable(copy);
  }

  /// Parses a `player_views` row.
  factory PlayerView.fromJson(Map<String, dynamic> json) {
    // 1. `board_view` is a list of rows; a pre-setup reveal may be empty.
    final Object? rawBoard = json['board_view'];
    final List<List<BoardCell>> board = <List<BoardCell>>[];
    if (rawBoard is List<dynamic>) {
      for (final Object? rawRow in rawBoard) {
        final List<BoardCell> row = <BoardCell>[];
        if (rawRow is List<dynamic>) {
          for (final Object? rawCell in rawRow) {
            row.add(BoardCell.fromJson(rawCell));
          }
        }
        board.add(row);
      }
    }

    // 2. The banner summary is optional.
    final Object? rawSummary = json['last_move_summary'];
    final LastMoveSummary? summary = rawSummary is Map<String, dynamic>
        ? LastMoveSummary.fromJson(rawSummary)
        : null;

    // 3. Counters default to zero and timestamps are parsed when present.
    final Object? rawCapturedCount = json['captured_enemy_count'];
    final Object? rawUpdatedAt = json['updated_at'];
    return PlayerView(
      matchId: json['match_id']?.toString() ?? '',
      playerId: json['player_id']?.toString() ?? '',
      boardView: board,
      lastMoveSummary: summary,
      capturedOwn: CapturedPiece.listFromJson(json['captured_own']),
      capturedEnemyCount:
          rawCapturedCount is num ? rawCapturedCount.toInt() : 0,
      updatedAt: rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null,
    );
  }

  /// Number of rows actually present (0 before the first move).
  int get rowCount => boardView.length;

  /// True once the server has stored a playable board.
  bool get hasBoard => boardView.length == BoardCoordinate.boardRows;

  /// Reads a cell by absolute board coordinate, or an empty square.
  BoardCell cellAt(BoardCoordinate coordinate) {
    // 1. Out-of-range reads are empty squares instead of exceptions.
    if (coordinate.row < 0 || coordinate.row >= boardView.length) {
      return const BoardCell.empty();
    }
    final List<BoardCell> row = boardView[coordinate.row];
    if (coordinate.col < 0 || coordinate.col >= row.length) {
      return const BoardCell.empty();
    }
    return row[coordinate.col];
  }

  /// Total number of own pieces lost.
  int get capturedOwnCount => capturedOwn.length;
}
