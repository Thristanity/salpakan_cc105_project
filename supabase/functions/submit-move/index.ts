/**
 * EDGE FUNCTION: submit-move
 * Runs one player's move through the server-authoritative arbiter and persists it.
 * Called by lib/core/services/match_service.dart when the board reports a tap-move.
 */

import { applyMove, type Position } from "../_shared/arbiter.ts";
import {
  ApiError,
  badRequest,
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
  applyMatchStats,
  insertMove,
  loadMatchForUser,
  loadProfile,
  loadVault,
  notifyUsers,
  saveVault,
  updateMatchExpecting,
  upsertViews,
  type NotificationTarget,
} from "../_shared/match_repo.ts";
import {
  buildPlayerView,
  matchStateFromRows,
  matchUpdateForMove,
  playerUuid,
  vaultUpdateFor,
} from "../_shared/match_state.ts";
import {
  matchFinishedNotification,
  yourTurnNotification,
} from "../_shared/notifications.ts";
import { createServiceClient, requireUser } from "../_shared/supabase.ts";

/** Reads one `{ row, col }` payload field, rejecting non-integers. */
function readPosition(value: unknown, field: string): Position {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    throw badRequest("INVALID_BODY", `${field} must be an object with row and col.`);
  }

  const record = value as Record<string, unknown>;
  const row = record.row;
  const col = record.col;

  if (
    typeof row !== "number" || !Number.isInteger(row) ||
    typeof col !== "number" || !Number.isInteger(col)
  ) {
    throw badRequest("INVALID_BODY", `${field} needs integer row and col values.`);
  }

  return { row, col };
}

/** Builds the two end-of-match pushes from the arbiter result. */
function finishedNotifications(
  matchId: string,
  playerA: string,
  playerB: string,
  winnerId: string | null,
  winReason: string,
  isDraw: boolean,
): NotificationTarget[] {
  const targets: NotificationTarget[] = [];

  for (const userId of [playerA, playerB]) {
    targets.push({
      userId,
      notification: matchFinishedNotification({
        matchId,
        viewerIsWinner: userId === winnerId,
        isDraw,
        winReason,
      }),
    });
  }

  return targets;
}

/** Handler: validates the turn, applies the move and fans out the result. */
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
    const from = readPosition(body.from, "from");
    const to = readPosition(body.to, "to");

    // 3. Authenticate and confirm this user is a player in the match.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const profile = await loadProfile(client, user.id);
    const { match, player } = await loadMatchForUser(
      client,
      matchId,
      user.id,
    );

    // 4. Only the player holding the turn may move in an ACTIVE match.
    if (match.status !== "ACTIVE") {
      throw conflict("INVALID_STATUS", "This match is not accepting moves.");
    }
    if (match.current_turn_id !== user.id) {
      throw forbidden("NOT_YOUR_TURN", "It is not your turn.");
    }

    // 5. Rebuild the authoritative state and let the arbiter decide.
    const vault = await loadVault(client, match.id);
    const state = matchStateFromRows(match, vault);
    const outcome = applyMove(state, from, to, { actingPlayerId: player });

    if (!outcome.valid || outcome.move === null) {
      throw unprocessable("INVALID_MOVE", "That move is not legal.", {
        moveError: outcome.error,
      });
    }
    const move = outcome.move;

    // 6. Persist the new board first; the vault's `updated_at` guard is the
    //    serialization point for concurrent writers.
    await saveVault(
      client,
      match.id,
      vaultUpdateFor(outcome.state, match),
      vault.updated_at,
    );

    // 7. Advance the turn (or finish the match) with a status/turn guard.
    const matchUpdate = matchUpdateForMove(outcome.state, match, new Date());
    const updated = await updateMatchExpecting(
      client,
      match.id,
      matchUpdate,
      { status: "ACTIVE", current_turn_id: user.id },
    );

    if (!updated) {
      throw conflict(
        "CONCURRENT_UPDATE",
        "The match changed while you were moving. Reload and try again.",
      );
    }

    // 8. Append the fog-of-war safe log row (coordinates + generic outcome).
    await insertMove(client, {
      match_id: match.id,
      move_number: move.moveNumber,
      player_id: user.id,
      from_pos: move.from,
      to_pos: move.to,
      outcome: move.outcome,
    });

    // 9. Refresh both players' views from the new board.
    await upsertViews(client, [
      buildPlayerView(updated, "A", outcome.state.board, move, updated.status),
      buildPlayerView(updated, "B", outcome.state.board, move, updated.status),
    ]);

    // 10. On a finished match: update stats once, then notify both players.
    const result = outcome.result;
    const isDraw = result?.isDraw ?? false;
    const winnerId = result?.winner ? playerUuid(match, result.winner) : null;

    if (outcome.gameOver && result !== null) {
      const playerB = playerUuid(match, "B");
      if (playerB === null) {
        throw new ApiError(
          500,
          "MATCH_CORRUPT",
          "The finished match has no second player.",
        );
      }

      await applyMatchStats(client, match.player_a, playerB, winnerId);
      await notifyUsers(
        client,
        finishedNotifications(
          match.id,
          match.player_a,
          playerB,
          winnerId,
          result.reason,
          isDraw,
        ),
      );
    } else if (updated.current_turn_id !== null) {
      // 11. Otherwise tell the next player it is their turn.
      await notifyUsers(client, [{
        userId: updated.current_turn_id,
        notification: yourTurnNotification({
          matchId: match.id,
          opponentUsername: profile.username,
          moveCount: move.moveNumber,
        }),
      }]);
    }

    // 12. Return the outcome so the board and banner can update.
    return jsonResponse({
      matchId: match.id,
      moveNumber: move.moveNumber,
      outcome: move.outcome,
      status: updated.status,
      currentTurnId: updated.current_turn_id,
      turnDeadline: updated.turn_deadline,
      winnerId: updated.winner_id,
      winReason: updated.win_reason,
      isDraw,
    });
  } catch (error) {
    return errorResponse(error);
  }
});
