/// TEMPLATE: BoardTemplate
/// Scaffold shell for every match screen: app bar, warning, info, board, actions.
/// Used by MatchPage (Milestone 5) around the RPS, first-player, active and
/// finished phases.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Layout skeleton with one optional slot and four required slots.
class BoardTemplate extends StatelessWidget {
  /// Creates the match shell from its named slots.
  const BoardTemplate({
    super.key,
    required this.appBar,
    required this.infoSlot,
    required this.boardSlot,
    required this.bottomSlot,
    this.warningSlot,
  });

  /// App bar slot with the phase title, room code and the move-log icon.
  final PreferredSizeWidget appBar;

  /// Optional inline warning, such as an expired clock or a draw offer.
  final Widget? warningSlot;

  /// Top info or banner slot, normally the turn header and info pills.
  final Widget infoSlot;

  /// Board slot: the 8x9 board or the current phase panel.
  final Widget boardSlot;

  /// Bottom actions or tray slot, pinned under the board.
  final Widget bottomSlot;

  @override
  Widget build(BuildContext context) {
    final Widget? warning = warningSlot;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The warning banner reuses the brass last-move tone.
    final Widget warningBanner = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.lastMoveHighlight.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.lastMoveHighlight.withValues(alpha: 0.45),
        ),
      ),
      child: warning ?? const SizedBox.shrink(),
    );

    // 2. Info, board and actions stack vertically; only the board scrolls.
    return Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (warning != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: warningBanner,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: infoSlot,
            ),

            // 3. The board scrolls so small phones never overflow.
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: boardSlot,
              ),
            ),
            // 4. The bottom slot holds the phase actions or the tray.
            Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: bottomSlot,
            ),
          ],
        ),
      ),
    );
  }
}
