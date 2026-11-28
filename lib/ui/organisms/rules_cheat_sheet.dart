/// ORGANISM: RulesCheatSheet
/// Scrollable legend of all fifteen ranks plus the short rule bullets.
/// Used by MatchPage (Milestone 5) behind the `?` help button.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/piece_rank.dart';
import '../../core/theme/app_theme.dart';
import '../atoms/piece_tile.dart';

/// Rank legend and rules summary; it reads no services and fetches nothing.
class RulesCheatSheet extends StatelessWidget {
  /// Creates the cheat sheet; the content is fully static.
  const RulesCheatSheet({super.key});

  /// Key for one rank row.
  static Key rankRowKey(PieceRank rank) => Key('rules-rank-${rank.code}');

  /// Key for the rules bullet list header.
  static const Key rulesHeaderKey = Key('rules-header');

  /// Plain English rules the arbiter enforces.
  static const List<String> ruleBullets = <String>[
    'Pieces move exactly one square up, down, left or right, never diagonally.',
    'Win by capturing the enemy Flag, or march your own Flag onto the enemy '
        'back rank.',
    'Thirty moves without a single challenge ends the match.',
    'A piece that repeats the same shuttle five times, or a chase of sixteen '
        'moves, ends in a draw.',
    'Each turn lasts 72 hours; after the deadline the opponent may claim a '
        'timeout win.',
    'Enemy ranks stay hidden until they are captured or the match finishes.',
  ];

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Title, then one row per rank in roster order.
    // 2. The rule bullets follow, so the sheet reads top to bottom.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Ranks & rules',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '15 ranks, 21 pieces. Ranks are printed only on your own pieces.',
              softWrap: true,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final PieceRank rank in PieceRank.values)
              _buildRankRow(context, rank),
            const SizedBox(height: 18),
            Text(
              'How the match works',
              key: RulesCheatSheet.rulesHeaderKey,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            for (final String rule in ruleBullets) _buildBullet(context, rule),
          ],
        ),
      ),
    );
  }

  /// One rank: insignia, name, special rule and how many the roster carries.
  Widget _buildRankRow(BuildContext context, PieceRank rank) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The same insignia painter used on the board keeps the legend honest.
    return Container(
      key: RulesCheatSheet.rankRowKey(rank),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 40,
            height: 40,
            child: PieceTile.faceUp(rank: rank, showRankLabel: true),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  rank.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  _specialNote(rank),
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '×${rank.rosterCount}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.brass,
            ),
          ),
        ],
      ),
    );
  }

  /// The one-line special behaviour of a rank.
  String _specialNote(PieceRank rank) {
    // 1. The Spy avoids strength comparisons, so it needs its own sentence.
    if (rank.isSpy) {
      return 'Beats every officer, but loses to a Private.';
    }

    // 2. The Flag loses every challenge and wins only on the back rank.
    if (rank.isFlag) {
      return 'Loses to every piece; reach the enemy back rank to win.';
    }

    // 3. Privates beat the Spy and lose to every officer.
    if (rank == PieceRank.private) {
      return 'Beats the Spy, loses to every officer.';
    }

    // 4. Officers simply compare printed strength.
    return 'Beats weaker officers, Privates and the Flag.';
  }

  /// One rule bullet with a brass marker.
  Widget _buildBullet(BuildContext context, String text) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. A short bullet keeps the list scannable during a live demo.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 5, right: 8),
            child: Icon(Icons.circle, size: 6, color: AppTheme.brass),
          ),
          Expanded(
            child: Text(
              text,
              softWrap: true,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
