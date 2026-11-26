/// MOLECULE: PlayerStatsStrip
/// Wins / Losses / Draws boxes, win rate and the Active/History toggle.
/// Used by HomeTemplate above the match list.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../atoms/stat_counter_box.dart';

/// The compact stats header of the single-screen Home page.
class PlayerStatsStrip extends StatelessWidget {
  /// Creates the stats strip from the profile counters.
  const PlayerStatsStrip({
    super.key,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.showHistory,
    required this.onTabChanged,
  });

  /// Key for the Active segment, used by the widget tests.
  static const Key activeTabKey = Key('stats-tab-active');

  /// Key for the History segment, used by the widget tests.
  static const Key historyTabKey = Key('stats-tab-history');

  /// Matches won.
  final int wins;

  /// Matches lost.
  final int losses;

  /// Matches drawn.
  final int draws;

  /// True while the History tab is selected.
  final bool showHistory;

  /// Reports the selected tab: false for Active, true for History.
  final ValueChanged<bool> onTabChanged;

  /// Completed matches used by the win-rate calculation.
  int get _played => wins + losses + draws;

  /// `72%` style label, or `--` before the first completed match.
  String get _winRateLabel {
    if (_played == 0) {
      return '--';
    }
    return '${(wins / _played * 100).round()}%';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The three counters and the win rate share one row.
    final Widget countersRow = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        StatCounterBox(
          label: 'Wins',
          value: wins,
          accentColor: AppTheme.moveHighlight,
        ),
        const SizedBox(width: 8),
        StatCounterBox(
          label: 'Losses',
          value: losses,
          accentColor: AppTheme.enemyPieceSurface,
        ),
        const SizedBox(width: 8),
        StatCounterBox(
          label: 'Draws',
          value: draws,
          accentColor: AppTheme.brass,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'Win rate',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                _winRateLabel,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    // 2. The Active/History toggle sits underneath and spans full width.
    final Widget toggleRow = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          _buildTab(context, label: 'Active', isHistoryTab: false),
          _buildTab(context, label: 'History', isHistoryTab: true),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[countersRow, const SizedBox(height: 12), toggleRow],
    );
  }

  /// One half of the Active/History segmented toggle.
  Widget _buildTab(
    BuildContext context, {
    required String label,
    required bool isHistoryTab,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Only the tab matching showHistory is highlighted.
    final bool isActive = showHistory == isHistoryTab;

    // 2. The whole segment is tappable and reports its own boolean.
    return Expanded(
      child: GestureDetector(
        key: isHistoryTab ? historyTabKey : activeTabKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => onTabChanged(isHistoryTab),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive
                ? scheme.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
