/// TEST: LobbyController
/// Verifies the single-stream grouping, the five-slot cap, the opponent cache
/// and the turn / finish alert emission.
/// Runs as part of flutter test.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:salpakan_cc105_project/controllers/lobby_alert.dart';
import 'package:salpakan_cc105_project/controllers/lobby_controller.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/profile.dart';

/// Builds one match row for a lobby scenario.
MatchModel _match({
  String id = 'm-1',
  MatchStatus status = MatchStatus.active,
  String? currentTurnId,
  String? playerB = 'user-b',
  String? winnerId,
  String? roomName,
  int moveCount = 0,
}) {
  return MatchModel(
    id: id,
    matchType: MatchModel.typeRoom,
    roomName: roomName,
    playerA: 'user-a',
    playerB: playerB,
    status: status,
    currentTurnId: currentTurnId,
    winnerId: winnerId,
    moveCount: moveCount,
  );
}

void main() {
  // 1. The controller touches WidgetsBinding for the lifecycle listener.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LobbyController', () {
    late StreamController<List<MatchModel>> stream;
    late LobbyController controller;
    late List<LobbyAlert> alerts;

    setUp(() async {
      stream = StreamController<List<MatchModel>>.broadcast();
      alerts = <LobbyAlert>[];
      controller = LobbyController(
        streamFactory: (String userId) => stream.stream,
        profileResolver: (Iterable<String> ids) async => <String, Profile>{
          for (final String id in ids) id: Profile(id: id, username: 'Bantay'),
        },
        ownProfileLoader: (String userId) async =>
            Profile(id: userId, username: 'Bantay'),
        challengeLoader: (String? excludeUserId) async => <MatchModel>[],
        watchLifecycle: false,
      );
      controller.alerts.listen(alerts.add);
      await controller.start('user-a');
    });

    tearDown(() async {
      controller.dispose();
      await stream.close();
    });

    test('the Realtime stream feeds the four sections', () async {
      // 1. Push one snapshot through the single subscription.
      stream.add(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a'),
        _match(id: 'm-2', currentTurnId: 'user-b'),
        _match(id: 'm-3', status: MatchStatus.finished, winnerId: 'user-a'),
      ]);
      await pumpEventQueue();

      // 2. Your Turn, Waiting and History each receive their row.
      expect(controller.yourTurn.single.id, 'm-1');
      expect(controller.waiting.single.id, 'm-2');
      expect(controller.history.single.id, 'm-3');
      expect(controller.actionNeeded, isEmpty);
      expect(controller.isLoading, isFalse);
    });

    test('an opponent draw offer lands in Action Needed', () async {
      // 1. The offer is the only thing standing between me and a move.
      controller.applyMatches(<MatchModel>[
        MatchModel(
          id: 'm-1',
          matchType: MatchModel.typeRoom,
          playerA: 'user-a',
          playerB: 'user-b',
          status: MatchStatus.active,
          currentTurnId: 'user-b',
          drawOfferedBy: 'user-b',
        ),
      ]);
      await pumpEventQueue();

      expect(controller.actionNeeded.single.id, 'm-1');
      expect(
        controller.statusLabelFor(controller.actionNeeded.single),
        'Draw offered',
      );
    });

    test('counts the five open slots and reports the cap', () async {
      final List<MatchModel> matches = <MatchModel>[
        for (int index = 0; index < 5; index += 1)
          _match(id: 'm-$index', currentTurnId: 'user-b'),
      ];

      controller.applyMatches(matches);
      await pumpEventQueue();

      expect(controller.openCount, 5);
      expect(controller.isAtCap, isTrue);
      expect(controller.slotLabel, 'Active Matches 5 / 5');
      expect(controller.slotIndexOf('m-4'), 4);
    });

    test('finished matches free their slot', () async {
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', status: MatchStatus.finished, winnerId: 'user-a'),
      ]);
      await pumpEventQueue();

      expect(controller.openCount, 0);
      expect(controller.isAtCap, isFalse);
    });

    test('a match that becomes my turn raises one alert', () async {
      // 1. The first snapshot is the baseline and never alerts.
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-b', roomName: 'Friday night'),
      ]);
      await pumpEventQueue();
      expect(alerts, isEmpty);

      // 2. The opponent moves, so the turn is mine and the alert fires.
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a', roomName: 'Friday night'),
      ]);
      await pumpEventQueue();
      expect(alerts, hasLength(1));
      expect(alerts.single.type, LobbyAlertType.yourTurn);
      expect(alerts.single.matchId, 'm-1');
      expect(alerts.single.message, contains('Friday night'));

      // 3. A repeated identical snapshot must not repeat the alert.
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a', roomName: 'Friday night'),
      ]);
      await pumpEventQueue();
      expect(alerts, hasLength(1));
    });

    test('a match that finishes raises the finished alert', () async {
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a'),
      ]);
      await pumpEventQueue();
      expect(alerts, isEmpty);

      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', status: MatchStatus.finished, winnerId: 'user-a'),
      ]);
      await pumpEventQueue();

      expect(alerts, hasLength(1));
      expect(alerts.single.type, LobbyAlertType.matchFinished);
      expect(controller.history, hasLength(1));
      expect(controller.statusLabelFor(controller.history.single), 'Victory');
    });

    test('resolves opponent usernames once and reuses them', () async {
      controller.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a', roomName: 'Friday night'),
      ]);
      await pumpEventQueue();

      final MatchModel match = controller.yourTurn.single;
      expect(controller.opponentNameFor(match), 'Bantay');
      expect(controller.cardTitle(match), 'Friday night');
      expect(controller.playerNames['user-b'], 'Bantay');
    });

    test('an open room is named instead of an opponent', () async {
      controller.applyMatches(<MatchModel>[
        _match(
          id: 'm-1',
          status: MatchStatus.waitingForOpponent,
          playerB: null,
        ),
      ]);
      await pumpEventQueue();

      final MatchModel match = controller.waiting.single;
      expect(controller.opponentNameFor(match), 'Waiting for opponent');
      expect(controller.cardTitle(match), 'Private room');
      expect(controller.clockLabelFor(match), 'Waiting for a player');
    });

    test('my own profile reloads when a match finishes', () async {
      // 1. This controller counts the own-profile reads and answers with them,
      //    so a reload is visible in the counters.
      int profileReads = 0;
      final LobbyController local = LobbyController(
        streamFactory: (String userId) => const Stream<List<MatchModel>>.empty(),
        snapshotLoader: (String userId) async => <MatchModel>[],
        profileResolver: (Iterable<String> ids) async => <String, Profile>{},
        ownProfileLoader: (String userId) async {
          profileReads += 1;
          return Profile(id: userId, username: 'Bantay', wins: profileReads);
        },
        challengeLoader: (String? excludeUserId) async => <MatchModel>[],
        watchLifecycle: false,
      );
      addTearDown(local.dispose);
      await local.start('user-a');

      // 2. The first snapshot is only the baseline, so nothing is read yet.
      local.applyMatches(<MatchModel>[
        _match(id: 'm-1', currentTurnId: 'user-a'),
      ]);
      await pumpEventQueue();
      expect(local.ownProfile, isNull);
      expect(profileReads, 0);

      // 3. The same match turning FINISHED reloads my profile by itself.
      local.applyMatches(<MatchModel>[
        _match(id: 'm-1', status: MatchStatus.finished, winnerId: 'user-a'),
      ]);
      await pumpEventQueue();
      expect(profileReads, 1);
      expect(local.ownProfile?.id, 'user-a');
      expect(local.ownProfile?.wins, 1);

      // 4. A repeated finished snapshot is not a new transition.
      local.applyMatches(<MatchModel>[
        _match(id: 'm-1', status: MatchStatus.finished, winnerId: 'user-a'),
      ]);
      await pumpEventQueue();
      expect(profileReads, 1);
      expect(local.ownProfile?.wins, 1);
    });

    test('refresh reloads my own profile', () async {
      // 1. The lobby snapshot is empty, so only the profile read is counted.
      int profileReads = 0;
      final LobbyController local = LobbyController(
        streamFactory: (String userId) => const Stream<List<MatchModel>>.empty(),
        snapshotLoader: (String userId) async => <MatchModel>[],
        profileResolver: (Iterable<String> ids) async => <String, Profile>{},
        ownProfileLoader: (String userId) async {
          profileReads += 1;
          return Profile(id: userId, username: 'Bantay', losses: profileReads);
        },
        challengeLoader: (String? excludeUserId) async => <MatchModel>[],
        watchLifecycle: false,
      );
      addTearDown(local.dispose);
      await local.start('user-a');
      expect(profileReads, 0);

      // 2. Resuming the app reads the rows and my counters once.
      await local.refresh();
      expect(profileReads, 1);
      expect(local.ownProfile?.losses, 1);
    });
  });
}
