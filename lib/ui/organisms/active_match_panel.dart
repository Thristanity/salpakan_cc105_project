/// ORGANISM: ActiveMatchPanel
/// ACTIVE phase: info pills, last-move banner, board, counters and actions.
/// Used by MatchPage (Milestone 5) inside BoardTemplate.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/models/board_cell.dart';
import '../../core/models/board_coordinate.dart';
import '../../core/models/last_move_summary.dart';
import '../../core/models/match_side.dart';
import '../atoms/status_pill.dart';
import '../molecules/captured_count_row.dart';
import '../molecules/last_move_banner.dart';
import '../molecules/match_info_pills.dart';
import 'salpakan_board.dart';

/// The whole in-play section, driven only by plain values and callbacks.
class ActiveMatchPanel extends StatelessWidget {
  /// Creates the panel for one ACTIVE match.
  const ActiveMatchPanel({
    super.key,
    required this.board,
    required this.viewer,
    required this.isMyTurn,
    required this.moveCount,
    required this.capturedCount,
    required this.lostCount,
    required this.onOpenMoveLog,
    required this.onOfferDraw,
    required this.onResign,
    this.onClaimTimeout,
    this.deadline,
    this.now,
    this.roomCode,
    this.lastMove,
    this.onMove,
    this.hasDrawOffer = false,
    this.drawOfferedByMe = false,
    this.onAcceptDraw,
    this.onDeclineDraw,
    this.canClaimTimeout = false,
    this.isBusy = false,
  });

  /// Key for the offer-draw button.
  static const Key offerDrawKey = Key('active-offer-draw');

  /// Key for the accept-draw button.
  static const Key acceptDrawKey = Key('active-accept-draw');

  /// Key for the decline-draw button.
  static const Key declineDrawKey = Key('active-decline-draw');

  /// Key for the resign button.
  static const Key resignKey = Key('active-resign');

  /// Key for the claim-timeout button.
  static const Key claimTimeoutKey = Key('active-claim-timeout');

  /// Eight rows of nine fog-of-war cells in stored row order.
  final List<List<BoardCell>> board;

  /// Seat of the signed-in player.
  final MatchSide viewer;

  /// True when the current turn belongs to the viewer.
  final bool isMyTurn;

  /// Total moves played so far.
  final int moveCount;

  /// Enemy pieces the viewer has eliminated.
  final int capturedCount;

  /// Own pieces the viewer has lost.
  final int lostCount;

  /// Opens the move log sheet.
  final VoidCallback onOpenMoveLog;

  /// Offers a draw to the opponent.
  final VoidCallback onOfferDraw;

  /// Resigns the match after the page confirms.
  final VoidCallback onResign;

  /// Claims the timeout win; only used when [canClaimTimeout] is true.
  final VoidCallback? onClaimTimeout;

  /// 72-hour deadline of the current turn, or null before it starts.
  final DateTime? deadline;

  /// Optional clock override so widget tests stay deterministic.
  final DateTime? now;

  /// Six-character room code for private rooms.
  final String? roomCode;

  /// Public summary of the last move, also drawn on the board.
  final LastMoveSummary? lastMove;

  /// Reports a tapped board move in stored coordinates.
  final void Function(BoardCoordinate from, BoardCoordinate to)? onMove;

  /// True when the opponent offered a draw that the viewer can answer.
  final bool hasDrawOffer;

  /// True when the viewer already offered a draw this turn.
  final bool drawOfferedByMe;

  /// Accepts the opponent draw offer.
  final VoidCallback? onAcceptDraw;

  /// Declines the opponent draw offer.
  final VoidCallback? onDeclineDraw;

  /// True when the 72-hour deadline has passed for the opponent.
  final bool canClaimTimeout;

  /// True while any match-action request is in flight.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    // 1. Turn headline and the compact match facts.
    // 2. The banner is tappable and opens the move log.
    // 3. The board carries the last-move arrow and reports legal taps.
    // 4. Counters and the draw / resign / timeout actions close the panel.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(
            label: isMyTurn ? 'Your turn' : 'Opponent turn',
            icon: isMyTurn ? Icons.play_arrow : Icons.hourglass_bottom,
            isMuted: !isMyTurn,
          ),
        ),
        const SizedBox(height: 8),
        MatchInfoPills(
          moveCount: moveCount,
          deadline: deadline,
          roomCode: roomCode,
          now: now,
        ),
        const SizedBox(height: 10),
        LastMoveBanner(summary: lastMove, onTap: onOpenMoveLog),
        const SizedBox(height: 10),
        SalpakanBoard(
          board: board,
          viewer: viewer,
          isMyTurn: isMyTurn && !isBusy,
          lastMove: lastMove,
          onMove: onMove,
        ),
        const SizedBox(height: 10),
        Center(
          child: CapturedCountRow(captured: capturedCount, lost: lostCount),
        ),
        const SizedBox(height: 14),
        _buildActions(),
      ],
    );
  }

  /// Draw controls, resign and the optional timeout claim.
  Widget _buildActions() {
    final List<Widget> buttons = <Widget>[];

    // 1. An opponent offer swaps the single draw button for Accept / Decline.
    if (hasDrawOffer) {
      buttons.add(
        OutlinedButton(
          key: ActiveMatchPanel.declineDrawKey,
          onPressed: isBusy ? null : onDeclineDraw,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Decline draw'),
        ),
      );
      buttons.add(
        FilledButton(
          key: ActiveMatchPanel.acceptDrawKey,
          onPressed: isBusy ? null : onAcceptDraw,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Accept draw'),
        ),
      );
    } else {
      final bool canOffer = !drawOfferedByMe && !isBusy;
      buttons.add(
        OutlinedButton(
          key: ActiveMatchPanel.offerDrawKey,
          onPressed: canOffer ? onOfferDraw : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
          child: Text(drawOfferedByMe ? 'Draw offered' : 'Offer draw'),
        ),
      );
    }

    // 2. Resign is always available, the timeout claim only when it applies.
    buttons.add(
      OutlinedButton(
        key: ActiveMatchPanel.resignKey,
        onPressed: isBusy ? null : onResign,
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
        child: const Text('Resign'),
      ),
    );
    if (canClaimTimeout) {
      buttons.add(
        FilledButton(
          key: ActiveMatchPanel.claimTimeoutKey,
          onPressed: isBusy ? null : onClaimTimeout,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Claim timeout'),
        ),
      );
    }

    // 3. A centred wrap keeps three buttons readable on a narrow phone.
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: buttons,
    );
  }
}
