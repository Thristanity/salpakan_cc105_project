/// TEST: MatchModel
/// Verifies parsing of the matches row and every lobby helper.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/rps_pick.dart';

/// Builds a representative matches row for the tests.
Map<String, dynamic> _row({String status = 'ACTIVE'}) => <String, dynamic>{
      'id': 'match-1',
      'room_code': 'ABC123',
      'room_name': 'Friday night',
      'match_type': MatchModel.typeRoom,
      'player_a': 'user-a',
      'player_b': 'user-b',
      'status': status,
      'player_a_ready': true,
      'player_b_ready': false,
      'rps_round': 2,
      'rps_a_ready_round': 2,
      'rps_b_ready_round': 1,
      'rps_winner': 'user-a',
      'last_rps_reveal': <String, dynamic>{
        'a_pick': 'ROCK',
        'b_pick': 'SCISSORS',
        'round': 2,
      },
      'current_turn_id': 'user-a',
      'turn_deadline': '2026-03-12T09:00:00.000Z',
      'draw_offered_by': null,
      'winner_id': null,
      'win_reason': null,
      'move_count': 4,
      'created_at': '2026-03-01T08:00:00.000Z',
      'updated_at': '2026-03-02T08:00:00.000Z',
    };

void main() {
  group('MatchModel', () {
    test('parses every stored column', () {
      final MatchModel match = MatchModel.fromJson(_row());
      expect(match.id, 'match-1');
      expect(match.roomCode, 'ABC123');
      expect(match.roomName, 'Friday night');
      expect(match.isRoom, isTrue);
      expect(match.status, MatchStatus.active);
      expect(match.playerAReady, isTrue);
      expect(match.playerBReady, isFalse);
      expect(match.rpsRound, 2);
      expect(match.lastRpsAPick, RpsPick.rock);
      expect(match.lastRpsBPick, RpsPick.scissors);
      expect(match.lastRpsRevealRound, 2);
      expect(match.moveCount, 4);
      expect(match.turnDeadline, isNotNull);
      expect(match.createdAt, isNotNull);
    });

    test('defaults an unknown status to waiting', () {
      final MatchModel match = MatchModel.fromJson(_row(status: 'WHATEVER'));
      expect(match.status, MatchStatus.waitingForOpponent);
    });

    test('resolves the seat of each player', () {
      final MatchModel match = MatchModel.fromJson(_row());
      expect(match.sideFor('user-a'), MatchSide.sideA);
      expect(match.sideFor('user-b'), MatchSide.sideB);
      expect(match.sideFor('user-c'), isNull);
      expect(match.isParticipant('user-b'), isTrue);
      expect(match.isParticipant('user-c'), isFalse);
      expect(match.opponentIdFor('user-a'), 'user-b');
      expect(match.opponentIdFor('user-b'), 'user-a');
      expect(match.isHost('user-a'), isTrue);
    });

    test('detects my turn and expiry', () {
      final MatchModel match = MatchModel.fromJson(_row());
      expect(match.isMyTurn('user-a'), isTrue);
      expect(match.isMyTurn('user-b'), isFalse);
      expect(match.hasExpired(DateTime.utc(2026, 3, 11)), isFalse);
      expect(match.hasExpired(DateTime.utc(2026, 3, 13)), isTrue);
    });

    test('detects a draw offer aimed at me', () {
      final Map<String, dynamic> row = _row();
      row['draw_offered_by'] = 'user-b';
      final MatchModel match = MatchModel.fromJson(row);
      expect(match.hasDrawOfferFor('user-a'), isTrue);
      expect(match.hasDrawOfferFor('user-b'), isFalse);
    });

    test('reads ready flags and owed rps picks', () {
      final Map<String, dynamic> row = _row(status: 'RPS');
      final MatchModel match = MatchModel.fromJson(row);
      expect(match.isReady(MatchSide.sideA), isTrue);
      expect(match.isReady(MatchSide.sideB), isFalse);
      expect(match.owesRpsPick(MatchSide.sideA), isFalse);
      expect(match.owesRpsPick(MatchSide.sideB), isTrue);
    });

    test('separates the current reveal from a tied earlier round', () {
      // 1. A tie on Round 1 leaves Round 2 as the live round.
      final MatchModel tie = MatchModel.fromJson(<String, dynamic>{
        ..._row(status: 'RPS'),
        'rps_round': 2,
        'rps_a_ready_round': 1,
        'rps_b_ready_round': 1,
        'last_rps_reveal': <String, dynamic>{
          'a_pick': 'PAPER',
          'b_pick': 'PAPER',
          'round': 1,
        },
      });

      // 2. The reveal is older than the round, and it was a tie.
      expect(tie.hasCurrentRpsReveal, isFalse);
      expect(tie.isRpsTieReveal, isTrue);
      expect(tie.owesRpsPick(MatchSide.sideA), isTrue);
      expect(tie.owesRpsPick(MatchSide.sideB), isTrue);

      // 3. The default row answers its own round and never ties.
      final MatchModel decided = MatchModel.fromJson(_row());
      expect(decided.hasCurrentRpsReveal, isTrue);
      expect(decided.isRpsTieReveal, isFalse);
    });

    test('reports a finished draw', () {
      final MatchModel match = MatchModel.fromJson(_row(status: 'FINISHED'));
      expect(match.status.isHistory, isTrue);
      expect(match.isDraw, isTrue);
      expect(match.isWinner('user-a'), isFalse);
    });
  });
}
