/// LOGIC: OutcomeLabels
/// Turns backend codes into the plain English used by the UI.
/// Used by the last-move banner, the move log and the endgame banner.
library;

/// Human readable labels for move outcomes and win reasons.
class OutcomeLabels {
  const OutcomeLabels._();

  /// Move outcome code for a move without a challenge.
  static const String moved = 'MOVED';

  /// Move outcome code when the attacking piece survives.
  static const String attackerWins = 'ATTACKER_WINS';

  /// Move outcome code when the defending piece survives.
  static const String defenderWins = 'DEFENDER_WINS';

  /// Move outcome code when both pieces are eliminated.
  static const String split = 'SPLIT';

  /// Win reason: the enemy Flag was captured.
  static const String flagCaptured = 'FLAG_CAPTURED';

  /// Win reason: a Flag reached the enemy back rank.
  static const String flagBackRank = 'FLAG_BACK_RANK';

  /// Win reason: the 30-move rule.
  static const String thirtyMoveRule = 'THIRTY_MOVE_RULE';

  /// Win reason: a piece repeated the same shuttle five times.
  static const String perpetualFive = 'PERPETUAL_5';

  /// Win reason: a piece repeated a 16-move chase.
  static const String perpetualSixteen = 'PERPETUAL_16';

  /// Win reason: the 72-hour clock ran out.
  static const String timeout = 'TIMEOUT';

  /// Win reason: a player resigned.
  static const String resign = 'RESIGN';

  /// Win reason: both players agreed to a draw.
  static const String agreement = 'AGREEMENT';

  /// Full sentence for a `moves.outcome` value.
  static String forMoveOutcome(String outcome) {
    // 1. Each generic outcome has one short sentence.
    if (outcome == moved) {
      return 'Moved without a challenge.';
    }
    if (outcome == attackerWins) {
      return 'The attacker won the challenge.';
    }
    if (outcome == defenderWins) {
      return 'The defender held the square.';
    }
    if (outcome == split) {
      return 'Both pieces were eliminated.';
    }

    // 2. Unknown codes fall back to the raw value so nothing is hidden.
    return outcome.isEmpty ? 'Move recorded.' : outcome;
  }

  /// Two-word chip label for a `moves.outcome` value.
  static String shortMoveOutcome(String outcome) {
    if (outcome == moved) {
      return 'Moved';
    }
    if (outcome == attackerWins) {
      return 'Attacker won';
    }
    if (outcome == defenderWins) {
      return 'Defender held';
    }
    if (outcome == split) {
      return 'Both lost';
    }
    return outcome.isEmpty ? 'Move' : outcome;
  }

  /// True when the outcome was a challenge (a piece was eliminated).
  static bool isChallenge(String outcome) =>
      outcome == attackerWins || outcome == defenderWins || outcome == split;

  /// Full sentence for a `matches.win_reason` value.
  static String forWinReason(String? reason) {
    // 1. The arbiter reasons come first.
    if (reason == flagCaptured) {
      return 'The enemy Flag was captured.';
    }
    if (reason == flagBackRank) {
      return 'A Flag reached the enemy back rank.';
    }
    if (reason == thirtyMoveRule) {
      return '30 moves without a challenge decided the match.';
    }
    if (reason == perpetualFive) {
      return 'A piece repeated the same shuttle five times.';
    }
    if (reason == perpetualSixteen) {
      return 'A piece repeated a 16-move chase.';
    }
    if (reason == timeout) {
      return 'The 72-hour turn clock ran out.';
    }

    // 2. RESIGN and AGREEMENT are written by match-action, not the arbiter.
    if (reason == resign) {
      return 'A player resigned.';
    }
    if (reason == agreement) {
      return 'Both players agreed to a draw.';
    }

    // 3. Unknown or missing reasons keep the screen readable.
    return 'The match is over.';
  }

  /// Short title for the endgame banner.
  static String winReasonTitle(String? reason) {
    if (reason == flagCaptured) {
      return 'Flag captured';
    }
    if (reason == flagBackRank) {
      return 'Flag on the back rank';
    }
    if (reason == thirtyMoveRule) {
      return '30-move rule';
    }
    if (reason == perpetualFive) {
      return 'Five-move repeat';
    }
    if (reason == perpetualSixteen) {
      return '16-move chase';
    }
    if (reason == timeout) {
      return 'Turn timeout';
    }
    if (reason == resign) {
      return 'Resignation';
    }
    if (reason == agreement) {
      return 'Draw agreed';
    }
    return 'Match finished';
  }

  /// True when the reason is one of the arbiter draw reasons.
  static bool isDrawReason(String? reason) =>
      reason == thirtyMoveRule ||
      reason == perpetualFive ||
      reason == perpetualSixteen;

  /// Every win reason the UI can show, used by the rules cheat sheet.
  static List<String> get allWinReasons => <String>[
        flagCaptured,
        flagBackRank,
        thirtyMoveRule,
        perpetualFive,
        perpetualSixteen,
        timeout,
        resign,
        agreement,
      ];
}
