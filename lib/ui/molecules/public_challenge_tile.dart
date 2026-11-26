/// MOLECULE: PublicChallengeTile
/// One open public challenge row with a wrapping title and a Join button.
/// Used by the Public tab of the PlaySheet.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/slot_colors.dart';
import '../../core/logic/slot_palette.dart';
import '../atoms/user_avatar.dart';

/// A browsable public challenge with either a Join or a Cancel action.
class PublicChallengeTile extends StatelessWidget {
  /// Creates one public challenge row.
  const PublicChallengeTile({
    super.key,
    required this.title,
    required this.creatorName,
    required this.slotIndex,
    required this.isOwner,
    required this.onJoin,
    required this.onCancel,
    this.isBusy = false,
  });

  /// Key for the 4px slot accent bar, used by the widget tests.
  static const Key accentBarKey = Key('challenge-tile-accent');

  /// Key for the single action button.
  static const Key actionButtonKey = Key('challenge-tile-action');

  /// Challenge title or taunt; it wraps and is never clipped.
  final String title;

  /// Username of the player who posted the challenge.
  final String creatorName;

  /// Position in the public list, rotated through the five palettes.
  final int slotIndex;

  /// True when the signed-in player posted this challenge.
  final bool isOwner;

  /// Joins the challenge (used when the player is not the owner).
  final VoidCallback onJoin;

  /// Cancels the challenge (used when the player is the owner).
  final VoidCallback onCancel;

  /// True while a join or cancel request is in flight.
  final bool isBusy;

  /// First letter of the creator name for the avatar atom.
  String get _initial {
    final String name = creatorName.trim();
    return name.isEmpty ? '?' : name.substring(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // 1. Reuse the same automatic five-slot palette as the lobby cards.
    final SlotPalette palette = SlotColors.forSlot(slotIndex);
    final Color surface = palette.surfaceFor(theme.brightness);
    final Color accent = palette.accentFor(theme.brightness);
    final Color textColor = theme.colorScheme.onSurface;

    // 2. Accent bar, wrapping content, then the single action button.
    return Container(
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    UserAvatar(
                      initial: _initial,
                      size: 34,
                      accentColor: accent,
                      semanticLabel: creatorName,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // 3. The title wraps across multiple lines and is
                          //    never reduced to a single clipped line.
                          Text(
                            title,
                            softWrap: true,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'by $creatorName',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildAction(accent),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Join button for visitors, Cancel button for the owner, or a spinner.
  Widget _buildAction(Color accent) {
    // 1. While busy the button is replaced by a small progress ring.
    if (isBusy) {
      return SizedBox(
        width: 84,
        height: 36,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          ),
        ),
      );
    }

    // 2. Owners cancel their own challenge, everyone else joins it.
    if (isOwner) {
      return OutlinedButton(
        key: actionButtonKey,
        onPressed: onCancel,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(84, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: accent,
          side: BorderSide(color: accent.withValues(alpha: 0.6)),
        ),
        child: const Text('Cancel', style: TextStyle(fontSize: 12)),
      );
    }
    return FilledButton(
      key: actionButtonKey,
      onPressed: onJoin,
      style: FilledButton.styleFrom(
        minimumSize: const Size(84, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: accent,
      ),
      child: const Text('Join', style: TextStyle(fontSize: 12)),
    );
  }
}
