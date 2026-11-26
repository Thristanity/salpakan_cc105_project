/// TEST: PlayerView and small contracts
/// Covers the fog-of-war view plus placements, moves and presets.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/captured_piece.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/last_move_summary.dart';
import 'package:salpakan_cc105_project/core/models/move_log_entry.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/models/player_view.dart';
import 'package:salpakan_cc105_project/core/models/saved_formation.dart';
import 'package:salpakan_cc105_project/core/models/starter_formation.dart';

/// Builds a representative player_views row for the tests.
Map<String, dynamic> _viewRow() => <String, dynamic>{
      'match_id': 'm-1',
      'player_id': 'user-a',
      'board_view': <dynamic>[
        <dynamic>[
          <String, dynamic>{'owner': 'A', 'rank': '5G', 'pieceId': 'A-5G-1'},
          null,
        ],
        <dynamic>[
          <String, dynamic>{'owner': 'B', 'rank': 'UNKNOWN', 'pieceId': null},
          null,
        ],
      ],
      'last_move_summary': <String, dynamic>{
        'from': <String, dynamic>{'row': 0, 'col': 0},
        'to': <String, dynamic>{'row': 0, 'col': 1},
        'outcome': 'MOVED',
        'moved_by': 'user-a',
      },
      'captured_own': <dynamic>[
        <String, dynamic>{'pieceId': 'A-PVT-1', 'rank': 'PVT'},
      ],
      'captured_enemy_count': 2,
      'updated_at': '2026-03-02T08:00:00.000Z',
    };

void main() {
  group('PlayerView', () {
    test('parses the fog-of-war board and counters', () {
      final PlayerView view = PlayerView.fromJson(_viewRow());
      expect(view.matchId, 'm-1');
      expect(view.playerId, 'user-a');
      expect(view.rowCount, 2);
      expect(view.hasBoard, isFalse);
      expect(view.capturedOwnCount, 1);
      expect(view.capturedEnemyCount, 2);
      expect(view.updatedAt, isNotNull);
      expect(view.lastMoveSummary?.outcome, 'MOVED');
    });

    test('reads cells with bounds checks', () {
      final PlayerView view = PlayerView.fromJson(_viewRow());
      expect(
        view.cellAt(const BoardCoordinate(row: 0, col: 0)).rank,
        PieceRank.fiveStarGeneral,
      );
      expect(
        view.cellAt(const BoardCoordinate(row: 1, col: 0)).hasHiddenRank,
        isTrue,
      );
      expect(view.cellAt(const BoardCoordinate(row: 5, col: 5)).isEmpty, isTrue);
      expect(view.cellAt(const BoardCoordinate(row: 0, col: 8)).isEmpty, isTrue);
    });

    test('tolerates an empty board view', () {
      final PlayerView view = PlayerView.fromJson(<String, dynamic>{
        'match_id': 'm-2',
        'player_id': 'user-a',
        'board_view': <dynamic>[],
      });
      expect(view.rowCount, 0);
      expect(view.capturedOwnCount, 0);
      expect(view.lastMoveSummary, isNull);
    });
  });

  group('LastMoveSummary', () {
    test('round trips the stored shape', () {
      final LastMoveSummary summary = LastMoveSummary.fromJson(
        <String, dynamic>{
          'from': <String, dynamic>{'row': 0, 'col': 0},
          'to': <String, dynamic>{'row': 0, 'col': 1},
          'outcome': 'SPLIT',
          'moved_by': 'user-b',
        },
      );
      expect(summary.outcome, 'SPLIT');
      expect(summary.wasMovedBy('user-b'), isTrue);
      expect(summary.toJson()['moved_by'], 'user-b');
    });
  });

  group('CapturedPiece', () {
    test('parses a list and skips unknown ranks', () {
      final List<CapturedPiece> captured = CapturedPiece.listFromJson(<dynamic>[
        <String, dynamic>{'pieceId': 'A-PVT-1', 'rank': 'PVT'},
        <String, dynamic>{'pieceId': 'A-XYZ-1', 'rank': 'XYZ'},
        'nope',
      ]);
      expect(captured.length, 1);
      expect(captured.first.rank, PieceRank.private);
      expect(captured.first.toJson()['rank'], 'PVT');
    });
  });

  group('MoveLogEntry', () {
    test('parses a moves row without ranks', () {
      final MoveLogEntry entry = MoveLogEntry.fromJson(<String, dynamic>{
        'move_number': 7,
        'player_id': 'user-a',
        'from_pos': <String, dynamic>{'row': 0, 'col': 0},
        'to_pos': <String, dynamic>{'row': 1, 'col': 0},
        'outcome': 'ATTACKER_WINS',
      });
      expect(entry.moveNumber, 7);
      expect(entry.wasPlayedBy('user-a'), isTrue);
      expect(entry.squaresLabel, 'A1 to A2');
      expect(entry.outcome, 'ATTACKER_WINS');
    });
  });

  group('FormationPlacement', () {
    test('parses, serialises and mirrors rows', () {
      final FormationPlacement? placement = FormationPlacement.tryParse(
        <String, dynamic>{'rank': 'FLG', 'row': 0, 'col': 4},
      );
      expect(placement, isNotNull);
      expect(placement!.toJson(), <String, dynamic>{'rank': 'FLG', 'row': 0, 'col': 4});
      expect(placement.copyWithRow(2).row, 2);
      expect(FormationPlacement.tryParse(<String, dynamic>{'rank': 'BAD'}), isNull);
    });
  });

  group('SavedFormation', () {
    test('validates the preset name', () {
      expect(SavedFormation.validateName('Blitz'), isNull);
      expect(SavedFormation.validateName('   '), isNotNull);
      expect(SavedFormation.validateName('xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'), isNotNull);
    });

    test('parses placements and reports completeness', () {
      final SavedFormation preset = SavedFormation.fromJson(<String, dynamic>{
        'id': 'p-1',
        'user_id': 'user-a',
        'name': 'Blitz',
        'placements': <dynamic>[
          <String, dynamic>{'rank': 'FLG', 'row': 0, 'col': 4},
        ],
      });
      expect(preset.name, 'Blitz');
      expect(preset.placements.length, 1);
      expect(preset.isComplete, isFalse);
    });
  });

  group('StarterFormation', () {
    test('reports completeness', () {
      final StarterFormation preset = StarterFormation(
        name: 'Test',
        description: 'Test preset',
        placements: <FormationPlacement>[],
      );
      expect(preset.isComplete, isFalse);
      expect(preset.placements, isEmpty);
    });
  });
}
