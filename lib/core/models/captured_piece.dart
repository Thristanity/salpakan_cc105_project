/// MODEL: CapturedPiece
/// One entry of player_views.captured_own, stored as pieceId plus rank.
/// Used by the captured count row and the rules cheat sheet.
library;

import 'piece_rank.dart';

/// A piece the viewer has lost, with the rank now public knowledge.
class CapturedPiece {
  const CapturedPiece({required this.pieceId, required this.rank});

  /// Deterministic backend id such as A-PVT-3.
  final String pieceId;

  /// Rank of the lost piece (always a real rank, never UNKNOWN).
  final PieceRank rank;

  /// Parses one captured_own entry, returning null for unusable values.
  static CapturedPiece? tryParse(Object? json) {
    // 1. Only objects with a known rank can be displayed.
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final PieceRank? rank = PieceRank.fromCode(json['rank']?.toString());
    if (rank == null) {
      return null;
    }

    // 2. The piece id is required by the backend contract.
    return CapturedPiece(
      pieceId: json['pieceId']?.toString() ?? '',
      rank: rank,
    );
  }

  /// Parses a whole captured_own array, skipping malformed entries.
  static List<CapturedPiece> listFromJson(Object? json) {
    // 1. Anything that is not a list means nothing captured yet.
    if (json is! List<dynamic>) {
      return <CapturedPiece>[];
    }

    // 2. Walk the entries once and keep the valid ones.
    final List<CapturedPiece> captured = <CapturedPiece>[];
    for (final Object? entry in json) {
      final CapturedPiece? piece = tryParse(entry);
      if (piece != null) {
        captured.add(piece);
      }
    }
    return captured;
  }

  /// Serialises back to the stored shape for fake payloads in tests.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'pieceId': pieceId,
        'rank': rank.code,
      };

  @override
  bool operator ==(Object other) =>
      other is CapturedPiece && other.pieceId == pieceId && other.rank == rank;

  @override
  int get hashCode => Object.hash(pieceId, rank);
}
