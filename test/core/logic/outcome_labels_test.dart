/// TEST: OutcomeLabels
/// Verifies move outcome and win reason sentences, including resign.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/outcome_labels.dart';

void main() {
  group('OutcomeLabels', () {
    test('labels the four move outcomes', () {
      expect(OutcomeLabels.forMoveOutcome('MOVED'), 'Moved without a challenge.');
      expect(OutcomeLabels.forMoveOutcome('SPLIT'), 'Both pieces were eliminated.');
      expect(
        OutcomeLabels.forMoveOutcome('ATTACKER_WINS'),
        'The attacker won the challenge.',
      );
      expect(
        OutcomeLabels.forMoveOutcome('DEFENDER_WINS'),
        'The defender held the square.',
      );
    });

    test('falls back for unknown or empty outcomes', () {
      expect(OutcomeLabels.forMoveOutcome(''), 'Move recorded.');
      expect(OutcomeLabels.forMoveOutcome('WHATEVER'), 'WHATEVER');
    });

    test('uses short chip labels', () {
      expect(OutcomeLabels.shortMoveOutcome('MOVED'), 'Moved');
      expect(OutcomeLabels.shortMoveOutcome('SPLIT'), 'Both lost');
    });

    test('flags challenges', () {
      expect(OutcomeLabels.isChallenge('MOVED'), isFalse);
      expect(OutcomeLabels.isChallenge('ATTACKER_WINS'), isTrue);
      expect(OutcomeLabels.isChallenge('SPLIT'), isTrue);
    });

    test('labels every win reason', () {
      expect(
        OutcomeLabels.forWinReason('FLAG_CAPTURED'),
        'The enemy Flag was captured.',
      );
      expect(
        OutcomeLabels.forWinReason('TIMEOUT'),
        'The 72-hour turn clock ran out.',
      );
      expect(OutcomeLabels.forWinReason('RESIGN'), 'A player resigned.');
      expect(
        OutcomeLabels.forWinReason('AGREEMENT'),
        'Both players agreed to a draw.',
      );
      expect(OutcomeLabels.forWinReason(null), 'The match is over.');
      expect(OutcomeLabels.allWinReasons.length, 8);
    });

    test('titles the endgame banner', () {
      expect(OutcomeLabels.winReasonTitle('FLAG_CAPTURED'), 'Flag captured');
      expect(OutcomeLabels.winReasonTitle('RESIGN'), 'Resignation');
      expect(OutcomeLabels.winReasonTitle(null), 'Match finished');
    });

    test('marks the arbiter draw reasons', () {
      expect(OutcomeLabels.isDrawReason('THIRTY_MOVE_RULE'), isTrue);
      expect(OutcomeLabels.isDrawReason('PERPETUAL_5'), isTrue);
      expect(OutcomeLabels.isDrawReason('FLAG_CAPTURED'), isFalse);
    });
  });
}
