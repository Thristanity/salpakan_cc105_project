/// ORGANISM: ChooseFirstPanel
/// CHOOSE_FIRST phase: the RPS winner picks who moves first, the loser waits.
/// Used by MatchPage (Milestone 5) as the board-slot content.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Two choice buttons for the winner, or a waiting card for the loser.
class ChooseFirstPanel extends StatelessWidget {
  /// Creates the panel from plain phase values.
  const ChooseFirstPanel({
    super.key,
    required this.isChooser,
    required this.opponentName,
    required this.onChooseSelf,
    required this.onChooseOpponent,
    this.isBusy = false,
  });

  /// Key for the `I move first` button.
  static const Key chooseSelfKey = Key('choose-first-self');

  /// Key for the `<opponent> moves first` button.
  static const Key chooseOpponentKey = Key('choose-first-opponent');

  /// Key for the waiting card shown to the RPS loser.
  static const Key waitingKey = Key('choose-first-waiting');

  /// True when the signed-in player won the toss and has to decide.
  final bool isChooser;

  /// Username of the other player, printed on the second button.
  final String opponentName;

  /// Reports that the viewer will take the first move.
  final VoidCallback onChooseSelf;

  /// Reports that the opponent will take the first move.
  final VoidCallback onChooseOpponent;

  /// True while the choice request is in flight.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The loser never sees the buttons, only a calm waiting card.
    if (!isChooser) {
      return Container(
        key: ChooseFirstPanel.waitingKey,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.hourglass_top, size: 28, color: AppTheme.brass),
            const SizedBox(height: 10),
            Text(
              'Waiting for $opponentName to choose who moves first.',
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(fontSize: 13.5, color: scheme.onSurface),
            ),
          ],
        ),
      );
    }

    // 2. The winner gets two equally clear options.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'You won the toss. Who moves first?',
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: ChooseFirstPanel.chooseSelfKey,
          onPressed: isBusy ? null : onChooseSelf,
          icon: const Icon(Icons.play_arrow, size: 18),
          label: const Text('I move first'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: ChooseFirstPanel.chooseOpponentKey,
          onPressed: isBusy ? null : onChooseOpponent,
          icon: const Icon(Icons.skip_next, size: 18),
          label: Text('$opponentName moves first'),
        ),
      ],
    );
  }
}
