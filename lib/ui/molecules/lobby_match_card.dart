/// MOLECULE: LobbyMatchCard
/// One open match card with automatic slot colours and a wrapping title.
/// Used by HomeTemplate for the Your Turn / Action Needed / Waiting lists.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/slot_colors.dart';
import '../../core/logic/slot_palette.dart';
import '../atoms/status_pill.dart';
import '../atoms/user_avatar.dart';

/// A tappable match summary card driven purely by plain values.
class LobbyMatchCard extends StatelessWidget {
  /// Creates one card for an open match slot.
  const LobbyMatchCard({
    super.key,
    required this.title,
    required this.opponentName,
    required this.statusLabel,
    required this.clockLabel,
    required this.slotIndex,
    required this.onTap,
  });

  /// Key for the 4px slot accent bar, used by the widget tests.
  static const Key accentBarKey = Key('lobby-card-accent');

  /// Room title or taunt; it wraps across as many lines as it needs.
  final String title;

  /// Username of the other player, or the waiting placeholder.
  final String opponentName;

  /// Pill text such as `Your turn` or `Waiting for opponent`.
  final String statusLabel;

  /// 72-hour clock label such as `2d 5h left`.
  final String clockLabel;

  /// Open-match slot index (0..4) that picks the automatic palette.
  final int slotIndex;

  /// Opens the match when the card is tapped.
  final VoidCallback onTap;

  /// First letter of the opponent name for the avatar atom.
  String get _initial {
    final String name = opponentName.trim();
    return name.isEmpty ? '?' : name.substring(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // 1. Resolve the automatic slot colours for the current brightness.
    final SlotPalette palette = SlotColors.forSlot(slotIndex);
    final Color surface = palette.surfaceFor(theme.brightness);
    final Color accent = palette.accentFor(theme.brightness);
    final Color textColor = theme.colorScheme.onSurface;

    // 2. Accent bar first, then the content column beside it.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(key: accentBarKey, width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // 3. The title wraps and is never clipped with an
                      //    ellipsis, exactly as the PRD requires.
                      Text(
                        title,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 4. Opponent avatar, name and the status pill.
                      Row(
                        children: <Widget>[
                          UserAvatar(
                            initial: _initial,
                            size: 32,
                            accentColor: accent,
                            semanticLabel: opponentName,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              opponentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: textColor.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(label: statusLabel, accentColor: accent),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // 5. The 72-hour clock and the open affordance.
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.schedule,
                            size: 14,
                            color: accent.withValues(alpha: 0.9),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              clockLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: textColor.withValues(alpha: 0.55),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
