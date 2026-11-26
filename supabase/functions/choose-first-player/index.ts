/**
 * EDGE FUNCTION: choose-first-player
 * The Rock-Paper-Scissors winner picks who makes the first move, starting the clock.
 * Called by lib/core/services/match_service.dart from the ChooseFirstPanel.
 */

import {
  conflict,
  errorResponse,
  forbidden,
  jsonResponse,
  preflight,
  readJsonBody,
  requireUuid,
  unprocessable,
} from "../_shared/http.ts";
import {
  loadMatchForUser,
  loadProfile,
  loadVault,
  notifyUsers,
  updateMatchExpecting,
  upsertViews,
} from "../_shared/match_repo.ts";
import {
  activeStateFromBoard,
  boardFromVault,
  buildPlayerView,
  playerIdForUser,
  turnDeadlineFrom,
} from "../_shared/match_state.ts";
import { yourTurnNotification } from "../_shared/notifications.ts";
import { createServiceClient, requireUser } from "../_shared/supabase.ts";

/** Handler: stores the first mover, initializes both views and starts the 72h clock. */
Deno.serve(async (req) => {
  // 1. Answer the browser's CORS preflight immediately.
  const options = preflight(req);
  if (options) {
    return options;
  }

  try {
    // 2. Parse and validate the command payload.
    const body = await readJsonBody(req);
    const matchId = requireUuid(body.matchId, "matchId");
    const firstPlayerId = requireUuid(body.firstPlayerId, "firstPlayerId");

    // 3. Authenticate and confirm this user is a player in the match.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const { match } = await loadMatchForUser(client, matchId, user.id);

    // 4. Only the RPS winner may choose, and only during CHOOSE_FIRST.
    if (match.status !== "CHOOSE_FIRST") {
      throw conflict(
        "INVALID_STATUS",
        "This match is not waiting for a first-player choice.",
      );
    }
    if (match.rps_winner !== user.id) {
      throw forbidden(
        "NOT_RPS_WINNER",
        "Only the Rock-Paper-Scissors winner can choose who moves first.",
      );
    }

    // 5. The choice must be one of the two players in this match.
    if (firstPlayerId !== match.player_a && firstPlayerId !== match.player_b) {
      throw unprocessable(
        "INVALID_FIRST_PLAYER",
        "firstPlayerId must be one of the two match players.",
      );
    }
    const firstPlayer = playerIdForUser(match, firstPlayerId);
    if (firstPlayer === null) {
      throw unprocessable(
        "INVALID_FIRST_PLAYER",
        "firstPlayerId must be one of the two match players.",
      );
    }

    // 6. Rebuild the ACTIVE state from the completed vault board.
    const vault = await loadVault(client, match.id);
    const state = activeStateFromBoard(
      boardFromVault(vault.board_state),
      firstPlayer,
    );

    // 7. Create both fog-of-war views before the match becomes visible.
    await upsertViews(client, [
      buildPlayerView(match, "A", state.board, null, "ACTIVE"),
      buildPlayerView(match, "B", state.board, null, "ACTIVE"),
    ]);

    // 8. Activate the match with a fresh 72-hour deadline; the guard makes a
    //    second click harmless.
    const activated = await updateMatchExpecting(
      client,
      match.id,
      {
        status: "ACTIVE",
        current_turn_id: firstPlayerId,
        turn_deadline: turnDeadlineFrom(new Date()),
      },
      { status: "CHOOSE_FIRST", rps_winner: user.id },
    );

    if (!activated) {
      throw conflict(
        "CONCURRENT_UPDATE",
        "The match changed while you were choosing. Reload and try again.",
      );
    }

    // 9. Tell the player who now holds the turn.
    const opponentOfFirst = firstPlayerId === match.player_a
      ? match.player_b
      : match.player_a;
    const opponentProfile = opponentOfFirst === null
      ? null
      : await loadProfile(client, opponentOfFirst);

    await notifyUsers(client, [{
      userId: firstPlayerId,
      notification: yourTurnNotification({
        matchId: match.id,
        opponentUsername: opponentProfile?.username ?? "Your opponent",
        moveCount: 0,
      }),
    }]);

    // 10. Return the timing data MatchPage needs for its 72h clock.
    return jsonResponse({
      matchId: match.id,
      status: activated.status,
      currentTurnId: activated.current_turn_id,
      turnDeadline: activated.turn_deadline,
    });
  } catch (error) {
    return errorResponse(error);
  }
});
