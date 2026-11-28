/// ORGANISM: WaitingRoomDialog
/// Compact dialog for a WAITING_FOR_OPPONENT room: title, code, copy, cancel.
/// Used by HomePage (Milestone 5) when a waiting card is tapped.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Shows the six-character room code and the two room actions.
class WaitingRoomDialog extends StatelessWidget {
  /// Creates the dialog from plain room values.
  const WaitingRoomDialog({
    super.key,
    required this.title,
    required this.roomCode,
    required this.onCopy,
    required this.onCancel,
  });

  /// Key for the large room code block.
  static const Key roomCodeKey = Key('waiting-room-code');

  /// Key for the Copy action.
  static const Key copyKey = Key('waiting-room-copy');

  /// Key for the Cancel Match action.
  static const Key cancelKey = Key('waiting-room-cancel');

  /// Room title or taunt; it wraps and is never clipped with an ellipsis.
  final String title;

  /// Six-character invite code the opponent has to type.
  final String roomCode;

  /// Copies the code to the clipboard; the page shows the SnackBar.
  final VoidCallback onCopy;

  /// Cancels the room through match-action.
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The PRD forbids ellipsis on room titles, so the title wraps freely.
    // 2. The code is large and letter-spaced so it can be read out loud.
    // 3. Copy is secondary, Cancel Match is destructive and filled.
    return AlertDialog(
      title: Text(
        title.isEmpty ? 'Waiting room' : title,
        softWrap: true,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Share this code so a friend can join your room.',
            softWrap: true,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.brass.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.brass.withValues(alpha: 0.5)),
            ),
            child: Text(
              roomCode,
              key: WaitingRoomDialog.roomCodeKey,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: 6,
                color: AppTheme.brass,
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          key: WaitingRoomDialog.copyKey,
          onPressed: onCopy,
          child: const Text('Copy'),
        ),
        FilledButton(
          key: WaitingRoomDialog.cancelKey,
          onPressed: onCancel,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Cancel Match'),
        ),
      ],
    );
  }
}
