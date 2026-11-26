/**
 * EDGE FUNCTION: join-match
 * Claims the open opponent slot of a private room or public challenge.
 * Called by lib/core/services/match_service.dart when the player taps Join.
 */

import {
  badRequest,
  conflict,
  errorResponse,
  jsonResponse,
  preflight,
  readJsonBody,
  requireUuid,
} from "../_shared/http.ts";
import {
  ensureMatchCapacity,
  findOpenMatchByRoomCode,
  findOpenPublicMatch,
  loadProfile,
  notifyUsers,
  updateMatchExpecting,
} from "../_shared/match_repo.ts";
import type { MatchRow } from "../_shared/match_state.ts";
import { matchJoinedNotification } from "../_shared/notifications.ts";
import {
  createServiceClient,
  requireUser,
  type ServiceClient,
} from "../_shared/supabase.ts";

/** Matches the room code format produced by create-match. */
const ROOM_CODE_PATTERN = /^[A-Z0-9]{6}$/;

/** Resolves the match the caller wants to join from either identifier. */
async function resolveTargetMatch(
  client: ServiceClient,
  body: Record<string, unknown>,
): Promise<MatchRow> {
  // 1. A room code always targets a private ROOM match.
  const roomCode = body.roomCode;
  if (typeof roomCode === "string" && roomCode.trim().length > 0) {
    const normalizedCode = roomCode.trim().toUpperCase();
    if (!ROOM_CODE_PATTERN.test(normalizedCode)) {
      throw badRequest("INVALID_BODY", "roomCode must be 6 characters.");
    }
    return await findOpenMatchByRoomCode(client, normalizedCode);
  }

  // 2. Otherwise the caller must send the public challenge's match id.
  if (body.matchId !== undefined && body.matchId !== null) {
    return await findOpenPublicMatch(
      client,
      requireUuid(body.matchId, "matchId"),
    );
  }

  throw badRequest("INVALID_BODY", "Provide roomCode or matchId.");
}

/** Handler: validates, claims player_b atomically and notifies the creator. */
Deno.serve(async (req) => {
  // 1. Answer the browser's CORS preflight immediately.
  const options = preflight(req);
  if (options) {
    return options;
  }

  try {
    // 2. Parse the command payload.
    const body = await readJsonBody(req);

    // 3. Authenticate and load the joiner's username for the push.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const profile = await loadProfile(client, user.id);

    // 4. Find the open match the caller pointed at.
    const target = await resolveTargetMatch(client, body);

    // 5. The creator cannot play against themselves.
    if (target.player_a === user.id) {
      throw conflict("MATCH_UNAVAILABLE", "You cannot join your own match.");
    }

    // 6. Enforce the five-open-match cap before claiming the slot.
    await ensureMatchCapacity(client, user.id);

    // 7. Claim player_b only while the slot is still open (race-safe).
    const claimed = await updateMatchExpecting(
      client,
      target.id,
      { player_b: user.id, status: "SETUP" },
      { player_b: null, status: "WAITING_FOR_OPPONENT" },
    );

    if (!claimed) {
      throw conflict("MATCH_UNAVAILABLE", "That match is no longer open.");
    }

    // 8. Tell the creator that an opponent arrived, ready to set up.
    await notifyUsers(client, [{
      userId: claimed.player_a,
      notification: matchJoinedNotification({
        matchId: claimed.id,
        joinerUsername: profile.username,
        roomName: claimed.room_name,
      }),
    }]);

    // 9. The client now routes both players to SetupPage.
    return jsonResponse({ matchId: claimed.id, status: claimed.status });
  } catch (error) {
    return errorResponse(error);
  }
});
