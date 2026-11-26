/// MOLECULE: MatchInfoPills
/// Compact move count, room code and 72-hour clock pills.
/// Used by the MatchPage header and the finished match summary.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/turn_clock.dart';
import '../atoms/status_pill.dart';

/// One row of match facts built from StatusPill atoms.
class MatchInfoPills extends StatelessWidget {
  /// Creates the info row from plain match values.
  const MatchInfoPills({
    super.key,
    required this.moveCount,
    this.deadline,
    this.roomCode,
    this.now,
  });

  /// Total moves played so far.
  final int moveCount;

  /// 72-hour deadline of the current turn, or null before it starts.
  final DateTime? deadline;

  /// Six-character room code, or null for public challenges.
  final String? roomCode;

  /// Optional clock override so the widget tests stay deterministic.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    // 1. Only private rooms show a room-code pill.
    final String? code = roomCode;
    final bool hasRoomCode = code != null && code.isNotEmpty;

    // 2. Wrap keeps the pills readable on narrow phones.
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        StatusPill(label: 'Moves $moveCount', icon: Icons.swap_horiz),
        if (hasRoomCode)
          StatusPill(
            label: 'Code $code',
            icon: Icons.key_outlined,
            isMuted: true,
          ),
        StatusPill(
          label: TurnClock.formatRemaining(deadline, now: now),
          icon: Icons.schedule,
          isMuted: true,
        ),
      ],
    );
  }
}
