/// MODEL: BoardCell
/// One fog-of-war square from the player_views board_view column.
/// Used by the board widget, the move-target helper and the tests.
library;

import 'match_side.dart';
import 'piece_rank.dart';

/// A single board square: empty, an own piece, or a masked enemy piece.
class BoardCell {
  const BoardCell({this.owner, this.rank, this.pieceId});

  /// A square with no piece on it.
  const BoardCell.empty()
      : owner = null,
        rank = null,
        pieceId = null;

  /// Seat that owns the piece, or null when the square is empty.
  final MatchSide? owner;

  /// True rank for own pieces; null while an enemy rank stays hidden.
  final PieceRank? rank;

  /// Backend piece id such as A-PVT-3; null while the rank is hidden.
  final String? pieceId;

  /// Parses one board_view entry. A JSON null becomes an empty square.
  factory BoardCell.fromJson(Object? json) {
    // 1. Null entries are empty squares (the backend stores null).
    if (json is! Map<String, dynamic>) {
      return const BoardCell.empty();
    }

    // 2. Owner is the arbiter seat (A or B), not a profile UUID.
    final Object? rawOwner = json['owner'];
    final MatchSide? owner =
        MatchSide.fromWireValue(rawOwner is String ? rawOwner : null);

    // 3. UNKNOWN (or anything unrecognised) keeps the rank hidden.
    final Object? rawRank = json['rank'];
    final PieceRank? rank =
        PieceRank.fromCode(rawRank is String ? rawRank : null);
    final Object? rawPieceId = json['pieceId'];
    final String? pieceId = rawPieceId is String ? rawPieceId : null;

    return BoardCell(owner: owner, rank: rank, pieceId: pieceId);
  }

  /// True when no piece stands on this square.
  bool get isEmpty => owner == null;

  /// True when a piece stands on this square.
  bool get isOccupied => owner != null;

  /// True when the square holds a piece whose rank is still hidden.
  bool get hasHiddenRank => isOccupied && rank == null;

  /// True when the piece belongs to the given seat.
  bool belongsTo(MatchSide side) => owner == side;

  /// Serialises back to the board_view shape (null for empty squares).
  Map<String, dynamic>? toJson() {
    // 1. Empty squares are stored as null in the jsonb array.
    if (isEmpty) {
      return null;
    }

    // 2. Hidden ranks keep the literal UNKNOWN marker.
    return <String, dynamic>{
      'owner': owner?.wireValue,
      'rank': rank?.code ?? 'UNKNOWN',
      'pieceId': pieceId,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is BoardCell &&
      other.owner == owner &&
      other.rank == rank &&
      other.pieceId == pieceId;

  @override
  int get hashCode => Object.hash(owner, rank, pieceId);

  @override
  String toString() =>
      isEmpty ? 'BoardCell.empty' : 'BoardCell(${owner?.wireValue}, $rank)';
}
