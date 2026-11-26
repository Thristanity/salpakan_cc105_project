/**
 * EDGE FUNCTION: match-action
 * Handles resign, draw offers, timeout claims and match cancellation.
 * Called by lib/core/services/match_service.dart from MatchPage action buttons.
 */

import {
  checkTimeout,
  type MatchLifecycleStatus,
} from "../_shared/arbiter.ts";
import {
  badRequest,
  conflict,
  errorResponse,
  forbidden,
  jsonResponse,
  preflight,
  readJsonBody,
  requireUuid,
} from "../_shared/http.ts";
import {
  applyMatchStats,
  loadMatchForUser,
  loadProfile,
  loadVault,
  loadView,
  notifyUsers,
  updateMatchExpecting,
  upsertViews,
  type NotificationTarget,
} from "../_shared/match_repo.ts";
import {
  buildRevealedView,
  type MatchRow,
  opponentUuid,
  playerIdForUser,
  playerUuid,
  tryBoardFromVault,
  type PlayerViewPayload,
} from "../_shared/match_state.ts";
import {
  drawOfferedNotification,
  matchFinishedNotification,
} from "../_shared/notifications.ts";
import {
  createServiceClient,
  requireUser,
  type ServiceClient,
} from "../_shared/supabase.ts";

/** The six commands MatchPage can send. */
type MatchAction =
  | "RESIGN"
  | "OFFER_DRAW"
  | "ACCEPT_DRAW"
  | "DECLINE_DRAW"
  | "CLAIM_TIMEOUT"
  | "CANCEL";

const MATCH_ACTIONS: readonly string[] = [
  "RESIGN",
  "OFFER_DRAW",
  "ACCEPT_DRAW",
  "DECLINE_DRAW",
  "CLAIM_TIMEOUT",
  "CANCEL",
];

/** Statuses where resigning is still meaningful. */
const RESIGNABLE_STATUSES: readonly MatchLifecycleStatus[] = [
  "SETUP",
  "RPS",
  "CHOOSE_FIRST",
  "ACTIVE",
];

/** Narrows an unknown request value to a supported action. */
function isMatchAction(value: unknown): value is MatchAction {
  return typeof value === "string" && MATCH_ACTIONS.includes(value);
}

/**
 * Runs the shared end-of-match work: stats, revealed views and final pushes.
 * A missing or partial pre-game board is safe because the reveal helper is
 * lenient and simply keeps the existing view contents.
 */
async function completeMatch(
  client: ServiceClient,
  match: MatchRow,
  winnerId: string | null,
  reason: string,
): Promise<void> {
  // 1. Update both profiles atomically (winner/loser or double draw).
  const playerB = playerUuid(match, "B");
  if (playerB !== null) {
    await applyMatchStats(client, match.player_a, playerB, winnerId);
  }

  // 2. Reveal both board views, tolerating an empty vault board.
  const vault = await loadVault(client, match.id);
  const board = tryBoardFromVault(vault.board_state);
  const views: PlayerViewPayload[] = [];

  for (const viewer of ["A", "B"] as const) {
    const viewerId = playerUuid(match, viewer);
    if (viewerId === null) {
      continue;
    }
    const existing = await loadView(client, match.id, viewerId);
    views.push(buildRevealedView(match, viewer, board, existing));
  }
  await upsertViews(client, views);

  // 3. Tell both players how the match ended.
  const isDraw = winnerId === null;
  const targets: NotificationTarget[] = [];

  for (const viewer of ["A", "B"] as const) {
    const viewerId = playerUuid(match, viewer);
    if (viewerId === null) {
      continue;
    }
    targets.push({
      userId: viewerId,
      notification: matchFinishedNotification({
        matchId: match.id,
        viewerIsWinner: viewerId === winnerId,
        isDraw,
        winReason: reason,
      }),
    });
  }

  await notifyUsers(client, targets);
}

/** Builds the uniform action response from the stored match row. */
function actionResponse(match: MatchRow): Response {
  return jsonResponse({
    matchId: match.id,
    status: match.status,
    winnerId: match.winner_id,
    winReason: match.win_reason,
    drawOfferedBy: match.draw_offered_by,
  });
}

/** Handler: dispatches one of the six actions after authorization checks. */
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
    if (!isMatchAction(body.action)) {
      throw badRequest(
        "INVALID_ACTION",
        "action must be RESIGN, OFFER_DRAW, ACCEPT_DRAW, DECLINE_DRAW, CLAIM_TIMEOUT or CANCEL.",
      );
    }
    const action = body.action;

    // 3. Authenticate and confirm this user is a player in the match.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const profile = await loadProfile(client, user.id);
    const { match, player } = await loadMatchForUser(
      client,
      matchId,
      user.id,
    );

    if (action === "RESIGN") {
      // 4. Resigning ends the match immediately, even before move one.
      if (!RESIGNABLE_STATUSES.includes(match.status)) {
        throw conflict(
          "INVALID_STATUS",
          "This match cannot be resigned right now.",
        );
      }
      const winnerId = opponentUuid(match, player);
      if (winnerId === null) {
        throw conflict("INVALID_STATUS", "This match has no opponent yet.");
      }

      const finished = await updateMatchExpecting(
        client,
        match.id,
        {
          status: "FINISHED",
          winner_id: winnerId,
          win_reason: "RESIGN",
          current_turn_id: null,
          turn_deadline: null,
          draw_offered_by: null,
        },
        { status: match.status },
      );

      if (!finished) {
        throw conflict(
          "CONCURRENT_UPDATE",
          "The match changed while you were resigning. Reload and try again.",
        );
      }

      await completeMatch(client, finished, winnerId, "RESIGN");
      return actionResponse(finished);
    }

    if (action === "OFFER_DRAW") {
      // 5. Only an active match can hold a pending draw offer.
      if (match.status !== "ACTIVE") {
        throw conflict(
          "INVALID_STATUS",
          "Draws can only be offered during active play.",
        );
      }

      const offered = await updateMatchExpecting(
        client,
        match.id,
        { draw_offered_by: user.id },
        { status: "ACTIVE", draw_offered_by: null },
      );

      if (!offered) {
        throw conflict(
          "DRAW_ALREADY_OFFERED",
          "A draw offer is already pending.",
        );
      }

      const opponentId = opponentUuid(match, player);
      if (opponentId !== null) {
        await notifyUsers(client, [{
          userId: opponentId,
          notification: drawOfferedNotification({
            matchId: match.id,
            offererUsername: profile.username,
          }),
        }]);
      }

      return actionResponse(offered);
    }

    if (action === "ACCEPT_DRAW") {
      // 6. Only the opponent of the offerer may accept, ending in a draw.
      if (match.status !== "ACTIVE") {
        throw conflict("INVALID_STATUS", "This match is not active.");
      }
      const offerer = match.draw_offered_by;
      if (offerer === null || offerer === user.id) {
        throw conflict(
          "DRAW_NOT_OFFERED",
          "There is no draw offer from your opponent to accept.",
        );
      }

      const finished = await updateMatchExpecting(
        client,
        match.id,
        {
          status: "FINISHED",
          winner_id: null,
          win_reason: "AGREEMENT",
          current_turn_id: null,
          turn_deadline: null,
          draw_offered_by: null,
        },
        { status: "ACTIVE", draw_offered_by: offerer },
      );

      if (!finished) {
        throw conflict(
          "CONCURRENT_UPDATE",
          "The draw offer changed. Reload and try again.",
        );
      }

      await completeMatch(client, finished, null, "AGREEMENT");
      return actionResponse(finished);
    }

    if (action === "DECLINE_DRAW") {
      // 7. Declining simply clears the pending offer; play continues.
      if (match.status !== "ACTIVE") {
        throw conflict("INVALID_STATUS", "This match is not active.");
      }
      const offerer = match.draw_offered_by;
      if (offerer === null || offerer === user.id) {
        throw conflict(
          "DRAW_NOT_OFFERED",
          "There is no draw offer from your opponent to decline.",
        );
      }

      const declined = await updateMatchExpecting(
        client,
        match.id,
        { draw_offered_by: null },
        { status: "ACTIVE", draw_offered_by: offerer },
      );

      if (!declined) {
        throw conflict(
          "CONCURRENT_UPDATE",
          "The draw offer changed. Reload and try again.",
        );
      }

      return actionResponse(declined);
    }

    if (action === "CLAIM_TIMEOUT") {
      // 8. Only the waiting player can claim, and only past the 72h deadline.
      if (match.status !== "ACTIVE") {
        throw conflict("INVALID_STATUS", "This match is not active.");
      }
      if (match.current_turn_id === null || match.turn_deadline === null) {
        throw conflict(
          "CLOCK_NOT_EXPIRED",
          "This match has no running turn clock.",
        );
      }
      if (match.current_turn_id === user.id) {
        throw conflict(
          "INVALID_ACTION",
          "You cannot claim a timeout on your own turn.",
        );
      }

      const currentTurnPlayer = playerIdForUser(match, match.current_turn_id);
      if (currentTurnPlayer === null) {
        throw conflict(
          "INVALID_STATUS",
          "The player holding the turn is no longer in this match.",
        );
      }

      // The arbiter owns the "strictly after the deadline" rule.
      const timeoutResult = checkTimeout(
        match.turn_deadline,
        new Date(),
        currentTurnPlayer,
      );
      if (timeoutResult === null) {
        throw conflict(
          "CLOCK_NOT_EXPIRED",
          "Your opponent still has time on the clock.",
        );
      }

      const winnerId = timeoutResult.winner === null
        ? null
        : playerUuid(match, timeoutResult.winner);
      if (winnerId === null) {
        throw conflict("INVALID_STATUS", "The timeout could not be awarded.");
      }

      const finished = await updateMatchExpecting(
        client,
        match.id,
        {
          status: "FINISHED",
          winner_id: winnerId,
          win_reason: "TIMEOUT",
          current_turn_id: null,
          turn_deadline: null,
          draw_offered_by: null,
        },
        { status: "ACTIVE", current_turn_id: match.current_turn_id },
      );

      if (!finished) {
        throw conflict(
          "CONCURRENT_UPDATE",
          "The match changed while you were claiming. Reload and try again.",
        );
      }

      await completeMatch(client, finished, winnerId, "TIMEOUT");
      return actionResponse(finished);
    }

    if (action === "CANCEL") {
      // 9. Only the creator can cancel a room that nobody has joined yet.
      if (match.status !== "WAITING_FOR_OPPONENT") {
        throw conflict(
          "INVALID_STATUS",
          "Only a waiting room can be cancelled.",
        );
      }
      if (match.player_a !== user.id) {
        throw forbidden(
          "FORBIDDEN",
          "Only the creator can cancel this match.",
        );
      }

      const cancelled = await updateMatchExpecting(
        client,
        match.id,
        { status: "CANCELLED" },
        { status: "WAITING_FOR_OPPONENT" },
      );

      if (!cancelled) {
        throw conflict(
          "CONCURRENT_UPDATE",
          "The match changed while you were cancelling. Reload and try again.",
        );
      }

      return actionResponse(cancelled);
    }

    // 10. Unreachable: isMatchAction already restricted the six commands.
    throw badRequest("INVALID_ACTION", "Unknown match action.");
  } catch (error) {
    return errorResponse(error);
  }
});
