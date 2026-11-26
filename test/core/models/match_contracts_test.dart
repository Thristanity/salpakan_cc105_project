/// TEST: Match contracts
/// Covers MatchSide, MatchStatus, Profile, RpsPick, PushEvent and errors.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/models/app_exception.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/profile.dart';
import 'package:salpakan_cc105_project/core/models/push_event.dart';
import 'package:salpakan_cc105_project/core/models/push_event_type.dart';
import 'package:salpakan_cc105_project/core/models/rps_pick.dart';

void main() {
  group('MatchSide', () {
    test('uses the stored A and B values', () {
      expect(MatchSide.sideA.wireValue, 'A');
      expect(MatchSide.sideB.wireValue, 'B');
      expect(MatchSide.sideA.opponent, MatchSide.sideB);
      expect(MatchSide.sideB.opponent, MatchSide.sideA);
    });

    test('parses wire values and rejects anything else', () {
      expect(MatchSide.fromWireValue('A'), MatchSide.sideA);
      expect(MatchSide.fromWireValue('B'), MatchSide.sideB);
      expect(MatchSide.fromWireValue('UNKNOWN'), isNull);
      expect(MatchSide.fromWireValue(null), isNull);
    });
  });

  group('MatchStatus', () {
    test('exposes all seven lifecycle statuses', () {
      expect(MatchStatus.values.length, 7);
      expect(MatchStatus.active.wireValue, 'ACTIVE');
      expect(MatchStatus.finished.wireValue, 'FINISHED');
    });

    test('five statuses keep an open slot', () {
      int open = 0;
      for (final MatchStatus status in MatchStatus.values) {
        if (status.isOpen) {
          open += 1;
        }
      }
      expect(open, 5);
      expect(MatchStatus.finished.isOpen, isFalse);
      expect(MatchStatus.cancelled.isOpen, isFalse);
    });

    test('finished and cancelled belong to history', () {
      expect(MatchStatus.finished.isHistory, isTrue);
      expect(MatchStatus.cancelled.isHistory, isTrue);
      expect(MatchStatus.active.isHistory, isFalse);
    });

    test('unknown values fall back to waiting', () {
      expect(MatchStatus.fromWireValue('NOPE'), MatchStatus.waitingForOpponent);
      expect(MatchStatus.fromWireValue(null), MatchStatus.waitingForOpponent);
    });
  });

  group('Profile', () {
    test('parses the explicit column list', () {
      final Profile profile = Profile.fromJson(<String, dynamic>{
        'id': 'user-1',
        'username': 'commander',
        'wins': 3,
        'losses': 1,
        'draws': 0,
      });
      expect(profile.id, 'user-1');
      expect(profile.username, 'commander');
      expect(profile.matchesPlayed, 4);
      expect(profile.winRate, 0.75);
      expect(profile.winRateLabel, '75%');
      expect(profile.initialLetter, 'C');
    });

    test('handles an empty record', () {
      final Profile profile = Profile.fromJson(<String, dynamic>{});
      expect(profile.matchesPlayed, 0);
      expect(profile.winRate, 0);
      expect(profile.initialLetter, '?');
    });
  });

  group('RpsPick', () {
    test('uses the uppercase wire values', () {
      expect(RpsPick.rock.wireValue, 'ROCK');
      expect(RpsPick.paper.wireValue, 'PAPER');
      expect(RpsPick.scissors.wireValue, 'SCISSORS');
    });

    test('follows the rock paper scissors cycle', () {
      expect(RpsPick.rock.winsAgainst(RpsPick.scissors), isTrue);
      expect(RpsPick.paper.winsAgainst(RpsPick.rock), isTrue);
      expect(RpsPick.scissors.winsAgainst(RpsPick.paper), isTrue);
      expect(RpsPick.rock.winsAgainst(RpsPick.paper), isFalse);
    });

    test('resolves winners and ties', () {
      expect(RpsPick.winnerOf(RpsPick.rock, RpsPick.paper), RpsPick.paper);
      expect(RpsPick.winnerOf(RpsPick.rock, RpsPick.rock), isNull);
    });
  });

  group('PushEventType', () {
    test('maps the five backend notification types', () {
      expect(PushEventType.fromWireValue('match_joined'), PushEventType.matchJoined);
      expect(PushEventType.fromWireValue('rps_ready'), PushEventType.rpsReady);
      expect(PushEventType.fromWireValue('your_turn'), PushEventType.yourTurn);
      expect(PushEventType.fromWireValue('draw_offered'), PushEventType.drawOffered);
      expect(PushEventType.fromWireValue('match_finished'), PushEventType.matchFinished);
      expect(PushEventType.fromWireValue('nope'), PushEventType.unknown);
    });
  });

  group('PushEvent', () {
    test('parses data with a match id', () {
      final PushEvent? event = PushEvent.tryParse(
        data: <String, dynamic>{'type': 'your_turn', 'matchId': 'm-1'},
        title: 'Your turn',
        body: 'You have 72 hours.',
      );
      expect(event, isNotNull);
      expect(event!.type, PushEventType.yourTurn);
      expect(event.matchId, 'm-1');
      expect(event.snackBarMessage, 'You have 72 hours.');
    });

    test('rejects a payload without a match id', () {
      expect(
        PushEvent.tryParse(data: <String, dynamic>{'type': 'your_turn'}),
        isNull,
      );
    });

    test('falls back to the title when the body is empty', () {
      final PushEvent? event = PushEvent.tryParse(
        data: <String, dynamic>{'type': 'match_finished', 'matchId': 'm-2'},
        title: 'Victory!',
      );
      expect(event!.snackBarMessage, 'Victory!');
    });
  });

  group('AppException', () {
    test('parses the error envelope', () {
      final AppException error = AppException.fromPayload(
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'MATCH_LIMIT_REACHED',
            'message': 'You already have 5 open matches.',
            'details': <String, dynamic>{'limit': 5},
          },
        },
        statusCode: 409,
      );
      expect(error.code, 'MATCH_LIMIT_REACHED');
      expect(error.message, 'You already have 5 open matches.');
      expect(error.statusCode, 409);
      expect(error.isValidationError, isFalse);
    });

    test('decodes a JSON string payload', () {
      final AppException error = AppException.fromPayload(
        '{"error":{"code":"FORBIDDEN","message":"Not your match."}}',
        statusCode: 403,
      );
      expect(error.code, 'FORBIDDEN');
      expect(error.message, 'Not your match.');
    });

    test('falls back for garbage payloads', () {
      final AppException error = AppException.fromPayload('<html>', statusCode: 500);
      expect(error.code, 'UNKNOWN_ERROR');
      expect(error.message, contains('Something went wrong'));
    });

    test('marks 422 failures as validation errors', () {
      final AppException error = AppException.fromPayload(
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'INVALID_SETUP',
            'message': 'Your formation is invalid.',
            'details': <String, dynamic>{'issues': <String>['missing flag']},
          },
        },
        statusCode: 422,
      );
      expect(error.isValidationError, isTrue);
    });

    test('builds timeout and auth helpers', () {
      expect(AppException.timeout('sign out').code, 'TIMEOUT');
      expect(AppException.auth().code, 'AUTH_ERROR');
    });
  });
}
