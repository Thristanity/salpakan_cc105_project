/// LOGIC: LobbyGrouping
/// Sorts the single `matches` stream into the Home sections and enforces the
/// five-match cap.
/// Used by LobbyController (Milestone 5) and the unit tests.
library;

import '../models/match_model.dart';
import '../models/match_side.dart';
import '../models/match_status.dart';
import 'lobby_group.dart';

/// Pure grouping and cap rules for the Home screen.
class LobbyGrouping {
  const LobbyGrouping._();

  /// Hard cap from the PRD: five unfinished matches per player.
  static const int maxOpenMatches = 5;

  /// Decides which section one match belongs to for the given player.
  static LobbyGroup groupFor({
    required MatchModel match,
    required String userId,
    DateTime? now,
  }) {
    // 1. Finished and cancelled matches always live under History.
    if (match.status.isHistory) {
      return LobbyGroup.history;
    }

    final DateTime clock = now ?? DateTime.now();

    // 2. Active matches: a draw offer or a claimable timeout needs me.
    if (match.status == MatchStatus.active) {
      if (match.hasDrawOfferFor(userId)) {
        return LobbyGroup.actionNeeded;
      }
      if (match.isMyTurn(userId)) {
        return LobbyGroup.yourTurn;
      }
      if (match.hasExpired(clock)) {
        return LobbyGroup.actionNeeded;
      }
      return LobbyGroup.waiting;
    }

    // 3. Setup: only the player who has not locked in owes an action.
    if (match.status == MatchStatus.setup) {
      final MatchSide? side = match.sideFor(userId);
      if (side != null && !match.isReady(side)) {
        return LobbyGroup.actionNeeded;
      }
      return LobbyGroup.waiting;
    }

    // 4. RPS: the player who still owes a pick is on the clock.
    if (match.status == MatchStatus.rps) {
      final MatchSide? side = match.sideFor(userId);
      if (side != null && match.owesRpsPick(side)) {
        return LobbyGroup.actionNeeded;
      }
      return LobbyGroup.waiting;
    }

    // 5. Choose first: only the RPS winner has to decide.
    if (match.status == MatchStatus.chooseFirst) {
      if (match.rpsWinnerId == userId) {
        return LobbyGroup.actionNeeded;
      }
      return LobbyGroup.waiting;
    }

    // 6. Open rooms simply wait for an opponent to join.
    return LobbyGroup.waiting;
  }

  /// Groups the player matches, preserving the incoming stream order.
  static Map<LobbyGroup, List<MatchModel>> group({
    required Iterable<MatchModel> matches,
    required String userId,
    DateTime? now,
  }) {
    // 1. Always expose all four keys so the UI can render empty sections.
    final Map<LobbyGroup, List<MatchModel>> grouped =
        <LobbyGroup, List<MatchModel>>{
      LobbyGroup.yourTurn: <MatchModel>[],
      LobbyGroup.actionNeeded: <MatchModel>[],
      LobbyGroup.waiting: <MatchModel>[],
      LobbyGroup.history: <MatchModel>[],
    };

    // 2. Place each match in its section, skipping matches I am not part of.
    for (final MatchModel match in matches) {
      if (!match.isParticipant(userId)) {
        continue;
      }
      final LobbyGroup group = groupFor(
        match: match,
        userId: userId,
        now: now,
      );
      grouped[group]!.add(match);
    }

    return grouped;
  }

  /// Only the matches that still use one of the five slots.
  static List<MatchModel> openMatches(
    Iterable<MatchModel> matches,
    String userId,
  ) {
    final List<MatchModel> open = <MatchModel>[];
    for (final MatchModel match in matches) {
      if (match.isParticipant(userId) && match.isOpen) {
        open.add(match);
      }
    }
    return open;
  }

  /// Only the finished and cancelled matches for the History tab.
  static List<MatchModel> historyMatches(
    Iterable<MatchModel> matches,
    String userId,
  ) {
    final List<MatchModel> history = <MatchModel>[];
    for (final MatchModel match in matches) {
      if (match.isParticipant(userId) && match.status.isHistory) {
        history.add(match);
      }
    }
    return history;
  }

  /// How many of the five slots are used.
  static int openSlotCount(
    Iterable<MatchModel> matches,
    String userId,
  ) =>
      openMatches(matches, userId).length;

  /// True while the player may create or join another match.
  static bool canOpenAnother(
    Iterable<MatchModel> matches,
    String userId,
  ) =>
      openSlotCount(matches, userId) < maxOpenMatches;

  /// `Active Matches 2 / 5` label for the header pill.
  static String slotLabel(Iterable<MatchModel> matches, String userId) =>
      'Active Matches ${openSlotCount(matches, userId)} / $maxOpenMatches';

  /// Slot index (0..4) per open match, used for the automatic card colors.
  static Map<String, int> slotIndexes(
    Iterable<MatchModel> matches,
    String userId,
  ) {
    // 1. Walk the open matches in stream order and number them 0..4.
    final Map<String, int> indexes = <String, int>{};
    final List<MatchModel> open = openMatches(matches, userId);
    for (int index = 0; index < open.length; index += 1) {
      indexes[open[index].id] = index;
    }
    return indexes;
  }
}
