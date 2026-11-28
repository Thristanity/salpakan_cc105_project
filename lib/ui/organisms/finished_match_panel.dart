/// ORGANISM: FinishedMatchPanel
/// FINISHED phase: result banner, win reason, full board reveal, back to home.
/// Used by MatchPage (Milestone 5) inside BoardTemplate.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/outcome_labels.dart';
import '../../core/models/board_cell.dart';
import '../../core/models/match_side.dart';
import '../../core/theme/app_theme.dart';
import 'salpakan_board.dart';

/// Shows the result of a finished match and the fully revealed board.
class FinishedMatchPanel extends StatelessWidget {
  /// Creates the panel from the winner ids and the revealed board.
  const FinishedMatchPanel({
    super.key,
    required this.board,
    required this.viewer,
    required this.viewerId,
    required this.winnerId,
    required this.winReason,
    required this.onBackToHome,
    this.opponentName = 'Opponent',
  });

  /// Key for the result banner.
  static const Key bannerKey = Key('finished-banner');

  /// Key for the back-to-home button.
  static const Key backHomeKey = Key('finished-back-home');

  /// Eight rows of nine revealed cells in stored row order.
  final List<List<BoardCell>> board;

  /// Seat of the signed-in player.
  final MatchSide viewer;

  /// Profile UUID of the signed-in player.
  final String viewerId;

  /// Profile UUID of the winner, or null for a draw.
  final String? winnerId;

  /// Backend code such as `FLAG_CAPTURED`, `TIMEOUT` or `AGREEMENT`.
  final String? winReason;

  /// Returns to the Home page.
  final VoidCallback onBackToHome;

  /// Username of the other player, printed in the banner.
  final String opponentName;

  /// True when the signed-in player won the match.
  bool get isVictory => winnerId != null && winnerId == viewerId;

  /// True when neither player won.
  bool get isDraw => winnerId == null;

  @override
  Widget build(BuildContext context) {
    // 1. Banner copy and tone come from the winner id.
    // 2. The win reason is explained with the shared OutcomeLabels helper.
    // 3. The board is fully revealed, then the way home.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildBanner(context),
        const SizedBox(height: 10),
        Text(
          OutcomeLabels.winReasonTitle(winReason),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          OutcomeLabels.forWinReason(winReason),
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        SalpakanBoard(board: board, viewer: viewer, isRevealed: true),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: FinishedMatchPanel.backHomeKey,
          onPressed: onBackToHome,
          icon: const Icon(Icons.home_outlined, size: 18),
          label: const Text('Back to Home'),
        ),
      ],
    );
  }

  /// Victory, defeat or draw banner with the matching icon and tone.
  Widget _buildBanner(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Pick the tone and copy for the three possible results.
    final Color tone;
    final IconData icon;
    final String title;
    final String subtitle;

    if (isDraw) {
      tone = AppTheme.brass;
      icon = Icons.handshake_outlined;
      title = 'Draw';
      subtitle = 'No winner this time.';
    } else if (isVictory) {
      tone = AppTheme.moveHighlight;
      icon = Icons.emoji_events_outlined;
      title = 'Victory';
      subtitle = 'You beat $opponentName.';
    } else {
      tone = AppTheme.enemyPieceSurface;
      icon = Icons.sentiment_dissatisfied_outlined;
      title = 'Defeat';
      subtitle = '$opponentName wins this one.';
    }

    // 2. One tinted card keeps the result readable in both themes.
    return Container(
      key: FinishedMatchPanel.bannerKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tone.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 34, color: tone),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: tone,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurface),
          ),
        ],
      ),
    );
  }
}
