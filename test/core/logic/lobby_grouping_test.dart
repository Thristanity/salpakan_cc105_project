/// TEST: LobbyGrouping
/// Verifies the Home sections, the open-slot cap and the slot indexes.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/lobby_group.dart';
import 'package:salpakan_cc105_project/core/logic/lobby_grouping.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';

/// Builds a match for one lobby scenario.
MatchModel _match({
  String id = 'm-1',
  String playerA = 'user-a',
  MatchStatus status = MatchStatus.active,
  String? currentTurnId,
  String? playerB = 'user-b',
  bool playerAReady = false,
  bool playerBReady = false,
  int rpsRound = 1,
  int rpsAReadyRound = 0,
  int rpsBReadyRound = 0,
  String? rpsWinnerId,
  String? drawOfferedBy,
  DateTime? turnDeadline,
  String? winnerId,
}) {
  return MatchModel(
    id: id,
    matchType: MatchModel.typeRoom,
    playerA: playerA,
    playerB: playerB,
    status: status,
    currentTurnId: currentTurnId,
    playerAReady: playerAReady,
    playerBReady: playerBReady,
    rpsRound: rpsRound,
    rpsAReadyRound: rpsAReadyRound,
    rpsBReadyRound: rpsBReadyRound,
    rpsWinnerId: rpsWinnerId,
    drawOfferedBy: drawOfferedBy,
    turnDeadline: turnDeadline,
    winnerId: winnerId,
  );
}

/// Groups one match for the signed-in user.
LobbyGroup _group(MatchModel match, {DateTime? now}) => LobbyGrouping.groupFor(
      match: match,
      userId: 'user-a',
      now: now ?? DateTime.utc(2026, 3, 2),
    );

void main() {
  group('LobbyGrouping', () {
    test('an active match on my turn is Your Turn', () {
      expect(_group(_match(currentTurnId: 'user-a')), LobbyGroup.yourTurn);
    });

    test('an active match on the opponent turn is Waiting', () {
      expect(_group(_match(currentTurnId: 'user-b')), LobbyGroup.waiting);
    });

    test('an expired opponent turn needs a claim', () {
      final MatchModel match = _match(
        currentTurnId: 'user-b',
        turnDeadline: DateTime.utc(2026, 3, 1),
      );
      expect(_group(match), LobbyGroup.actionNeeded);
    });

    test('a draw offer needs an answer', () {
      final MatchModel match = _match(
        currentTurnId: 'user-b',
        drawOfferedBy: 'user-b',
      );
      expect(_group(match), LobbyGroup.actionNeeded);
    });

    test('setup waits only when I already locked in', () {
      expect(
        _group(_match(status: MatchStatus.setup)),
        LobbyGroup.actionNeeded,
      );
      expect(
        _group(_match(status: MatchStatus.setup, playerAReady: true)),
        LobbyGroup.waiting,
      );
    });

    test('rps waits only after my pick is stored', () {
      expect(
        _group(_match(status: MatchStatus.rps, rpsRound: 2)),
        LobbyGroup.actionNeeded,
      );
      expect(
        _group(
          _match(
            status: MatchStatus.rps,
            rpsRound: 2,
            rpsAReadyRound: 2,
          ),
        ),
        LobbyGroup.waiting,
      );
    });

    test('choose first is only mine when I won rps', () {
      expect(
        _group(_match(status: MatchStatus.chooseFirst, rpsWinnerId: 'user-a')),
        LobbyGroup.actionNeeded,
      );
      expect(
        _group(_match(status: MatchStatus.chooseFirst, rpsWinnerId: 'user-b')),
        LobbyGroup.waiting,
      );
    });

    test('open rooms and finished matches land correctly', () {
      expect(
        _group(_match(status: MatchStatus.waitingForOpponent, playerB: null)),
        LobbyGroup.waiting,
      );
      expect(
        _group(_match(status: MatchStatus.finished)),
        LobbyGroup.history,
      );
      expect(
        _group(_match(status: MatchStatus.cancelled)),
        LobbyGroup.history,
      );
    });

    test('group keeps stream order and drops foreign matches', () {
      final Map<LobbyGroup, List<MatchModel>> grouped = LobbyGrouping.group(
        matches: <MatchModel>[
          _match(id: 'm-1', currentTurnId: 'user-a'),
          _match(id: 'm-2', status: MatchStatus.finished),
          _match(id: 'm-3', currentTurnId: 'user-b'),
          _match(id: 'm-4', playerA: 'user-z'),
        ],
        userId: 'user-a',
        now: DateTime.utc(2026, 3, 2),
      );
      expect(grouped.length, 4);
      expect(grouped[LobbyGroup.yourTurn]!.single.id, 'm-1');
      expect(grouped[LobbyGroup.waiting]!.single.id, 'm-3');
      expect(grouped[LobbyGroup.history]!.single.id, 'm-2');
      expect(grouped[LobbyGroup.actionNeeded], isEmpty);
    });

    test('enforces the five open match cap', () {
      final List<MatchModel> matches = <MatchModel>[];
      for (int index = 0; index < 5; index += 1) {
        matches.add(_match(id: 'm-$index', currentTurnId: 'user-b'));
      }
      expect(LobbyGrouping.openSlotCount(matches, 'user-a'), 5);
      expect(LobbyGrouping.canOpenAnother(matches, 'user-a'), isFalse);
      expect(LobbyGrouping.maxOpenMatches, 5);
      expect(
        LobbyGrouping.slotLabel(matches, 'user-a'),
        'Active Matches 5 / 5',
      );
      expect(LobbyGrouping.slotIndexes(matches, 'user-a')['m-4'], 4);
    });

    test('finished matches free their slot', () {
      final List<MatchModel> matches = <MatchModel>[
        _match(id: 'm-1', status: MatchStatus.finished),
      ];
      expect(LobbyGrouping.openSlotCount(matches, 'user-a'), 0);
      expect(LobbyGrouping.canOpenAnother(matches, 'user-a'), isTrue);
      expect(LobbyGrouping.historyMatches(matches, 'user-a').length, 1);
    });
  });
}
