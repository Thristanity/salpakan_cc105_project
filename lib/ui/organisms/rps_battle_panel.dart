/// ORGANISM: RpsBattlePanel
/// RPS phase UI: round indicator, pick grid, lock-in button and reveal summary.
/// Used by MatchPage (Milestone 5) as the board-slot content.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/rps_pick.dart';
import '../../core/theme/app_theme.dart';
import '../atoms/status_pill.dart';
import '../molecules/rps_pick_grid.dart';

/// Lets the player lock one pick per round and explains the reveal.
class RpsBattlePanel extends StatefulWidget {
  /// Creates the panel from plain RPS state.
  const RpsBattlePanel({
    super.key,
    required this.round,
    required this.opponentName,
    required this.myLockedPick,
    required this.opponentLockedPick,
    required this.onLockIn,
    this.isTie = false,
    this.isBusy = false,
  });

  /// Key for the lock-in button.
  static const Key lockInKey = Key('rps-lock-in');

  /// Key for the tie summary card.
  static const Key tieKey = Key('rps-tie');

  /// Key for the reveal summary card.
  static const Key revealKey = Key('rps-reveal');

  /// Current RPS round, starting at 1.
  final int round;

  /// Username of the other player, printed in the reveal line.
  final String opponentName;

  /// Pick the viewer already locked in, or null while they still owe one.
  final RpsPick? myLockedPick;

  /// Pick the opponent revealed, or null until the round is resolved.
  final RpsPick? opponentLockedPick;

  /// Reports the chosen pick when the lock-in button is tapped.
  final ValueChanged<RpsPick> onLockIn;

  /// True when the last reveal was a tie, which replays the round.
  final bool isTie;

  /// True while the lock-in request is in flight.
  final bool isBusy;

  @override
  State<RpsBattlePanel> createState() => _RpsBattlePanelState();
}

/// Holds the pick highlighted before the player locks it in.
class _RpsBattlePanelState extends State<RpsBattlePanel> {
  /// Pick highlighted in the grid; null until the player taps one.
  RpsPick? _selected;

  @override
  Widget build(BuildContext context) {
    final bool hasLocked = widget.myLockedPick != null;

    // 1. Round indicator first, then the three-button pick grid.
    // 2. The button is replaced by a waiting line once the pick is stored.
    // 3. The tie or reveal summary closes the panel.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            StatusPill(
              label: 'Round ${widget.round}',
              icon: Icons.casino_outlined,
            ),
            const Spacer(),
            StatusPill(
              label: hasLocked ? 'Locked in' : 'Your pick',
              icon: hasLocked ? Icons.lock_outline : Icons.touch_app_outlined,
              isMuted: !hasLocked,
            ),
          ],
        ),
        const SizedBox(height: 12),
        RpsPickGrid(
          selected: _selected,
          lockedPick: widget.myLockedPick,
          onPick: hasLocked || widget.isBusy
              ? null
              : (RpsPick pick) => setState(() => _selected = pick),
        ),
        const SizedBox(height: 12),
        if (!hasLocked)
          FilledButton(
            key: RpsBattlePanel.lockInKey,
            onPressed: _selected == null || widget.isBusy
                ? null
                : () => widget.onLockIn(_selected!),
            child: const Text('Lock in pick'),
          )
        else
          Text(
            'Waiting for ${widget.opponentName} to lock a pick.',
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(
              fontSize: 12.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        if (widget.isTie) ...<Widget>[
          const SizedBox(height: 12),
          _buildSummaryCard(
            key: RpsBattlePanel.tieKey,
            icon: Icons.refresh,
            title: 'Tie! Replaying round ${widget.round}',
            detail: 'Both players picked the same hand.',
            tone: AppTheme.lastMoveHighlight,
          ),
        ] else if (widget.opponentLockedPick != null) ...<Widget>[
          const SizedBox(height: 12),
          _buildSummaryCard(
            key: RpsBattlePanel.revealKey,
            icon: Icons.visibility_outlined,
            title:
                '${widget.opponentName} played '
                '${widget.opponentLockedPick!.label}',
            detail: 'You played ${widget.myLockedPick?.label ?? 'nothing'}.',
            tone: AppTheme.selectionOutline,
          ),
        ],
      ],
    );
  }

  /// Tie or reveal card, tinted with the tone that belongs to the moment.
  Widget _buildSummaryCard({
    required Key key,
    required IconData icon,
    required String title,
    required String detail,
    required Color tone,
  }) {
    // 1. A tinted container keeps the summary distinct from the pick grid.
    return Container(
      key: key,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: tone,
                  ),
                ),
                Text(
                  detail,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
