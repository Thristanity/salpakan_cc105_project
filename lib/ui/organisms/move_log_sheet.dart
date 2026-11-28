/// ORGANISM: MoveLogSheet
/// Scrollable fog-of-war safe history: number, player, squares and outcome.
/// Used by MatchPage (Milestone 5) when the banner or log icon is tapped.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/outcome_labels.dart';
import '../../core/models/move_log_entry.dart';
import '../atoms/status_pill.dart';

/// Shows the move list together with its loading and empty states.
class MoveLogSheet extends StatelessWidget {
  /// Creates the sheet from the fetched entries and the player name map.
  const MoveLogSheet({
    super.key,
    required this.entries,
    required this.viewerId,
    required this.playerNames,
    this.isLoading = false,
  });

  /// Key for the loading spinner.
  static const Key loadingKey = Key('move-log-loading');

  /// Key for the empty-state text.
  static const Key emptyKey = Key('move-log-empty');

  /// Key for one entry row.
  static Key entryKey(int moveNumber) => Key('move-log-entry-$moveNumber');

  /// Moves in ascending move_number order.
  final List<MoveLogEntry> entries;

  /// Profile UUID of the signed-in player, printed as `You`.
  final String viewerId;

  /// Username per profile UUID, supplied by the page.
  final Map<String, String> playerNames;

  /// True while the moves query is still running.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    // 1. Loading wins over everything so the sheet never looks empty.
    if (isLoading) {
      return const SizedBox(
        key: MoveLogSheet.loadingKey,
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // 2. No moves yet is a friendly empty state, not an error.
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No moves yet. The first move appears here once it is played.',
          key: MoveLogSheet.emptyKey,
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    // 3. Otherwise one row per move, oldest first.
    return SafeArea(
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        itemCount: entries.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: 2),
        itemBuilder: (BuildContext context, int index) =>
            _buildEntry(context, entries[index]),
      ),
    );
  }

  /// One logged move: `#3 · Bantay · A3 → A4` plus the outcome pill.
  Widget _buildEntry(BuildContext context, MoveLogEntry entry) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The viewer reads `You`, everyone else is looked up by profile id.
    final String playerLabel = entry.wasPlayedBy(viewerId)
        ? 'You'
        : (playerNames[entry.playerId] ?? 'Player');

    // 2. Coordinates and the generic outcome never reveal a rank.
    return Container(
      key: MoveLogSheet.entryKey(entry.moveNumber),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 34,
            child: Text(
              '#${entry.moveNumber}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$playerLabel · ${entry.from.squareName} → ${entry.to.squareName}',
              softWrap: true,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: OutcomeLabels.shortMoveOutcome(entry.outcome),
            isMuted: !OutcomeLabels.isChallenge(entry.outcome),
          ),
        ],
      ),
    );
  }
}
