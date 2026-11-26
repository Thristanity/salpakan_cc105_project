/**
 * EDGE FUNCTION: create-match
 * Opens a private room (6-char code) or a public challenge for the signed-in player.
 * Called by lib/core/services/match_service.dart from the PlaySheet.
 */

import {
  ApiError,
  badRequest,
  errorResponse,
  jsonResponse,
  optionalString,
  preflight,
  readJsonBody,
} from "../_shared/http.ts";
import {
  deleteMatch,
  ensureMatchCapacity,
  insertMatch,
  insertVault,
  loadProfile,
  type NewMatchValues,
} from "../_shared/match_repo.ts";
import type { MatchRow } from "../_shared/match_state.ts";
import {
  createServiceClient,
  requireUser,
  type ServiceClient,
} from "../_shared/supabase.ts";

/** Uppercase alphabet without I, O, 0 and 1 so codes are easy to read aloud. */
const ROOM_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const ROOM_CODE_LENGTH = 6;
const ROOM_CODE_ATTEMPTS = 5;
const MAX_ROOM_NAME_LENGTH = 80;

/** Draws a fresh six-character room code from the platform CSPRNG. */
function generateRoomCode(): string {
  // 1. Fill six random bytes.
  const bytes = new Uint8Array(ROOM_CODE_LENGTH);
  crypto.getRandomValues(bytes);

  // 2. Map each byte onto the unambiguous alphabet.
  let code = "";
  for (const byte of bytes) {
    code += ROOM_CODE_ALPHABET[byte % ROOM_CODE_ALPHABET.length];
  }
  return code;
}

/** Inserts a private room, retrying when the generated code is already taken. */
async function insertRoomMatch(
  client: ServiceClient,
  playerId: string,
  roomName: string,
): Promise<MatchRow> {
  for (let attempt = 1; attempt <= ROOM_CODE_ATTEMPTS; attempt += 1) {
    const values: NewMatchValues = {
      player_a: playerId,
      match_type: "ROOM",
      room_code: generateRoomCode(),
      room_name: roomName,
      status: "WAITING_FOR_OPPONENT",
    };

    try {
      return await insertMatch(client, values);
    } catch (error) {
      // 1. Only a duplicate code is retryable; everything else rethrows.
      const isDuplicateCode = error instanceof ApiError &&
        error.code === "ROOM_CODE_TAKEN";
      if (!isDuplicateCode) {
        throw error;
      }
    }
  }

  // 2. Five collisions in a row means the caller should simply try again.
  throw new ApiError(
    500,
    "ROOM_CODE_EXHAUSTED",
    "Could not allocate a room code. Try again.",
  );
}

/** Handler: validates the request, enforces the cap and inserts the match. */
Deno.serve(async (req) => {
  // 1. Answer the browser's CORS preflight immediately.
  const options = preflight(req);
  if (options) {
    return options;
  }

  try {
    // 2. Parse and validate the command payload.
    const body = await readJsonBody(req);
    const matchType = body.matchType;
    if (matchType !== "ROOM" && matchType !== "PUBLIC") {
      throw badRequest(
        "INVALID_MATCH_TYPE",
        'matchType must be "ROOM" or "PUBLIC".',
      );
    }
    const requestedRoomName = optionalString(
      body.roomName,
      "roomName",
      MAX_ROOM_NAME_LENGTH,
    );

    // 3. Authenticate the player and load their profile for the default title.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const profile = await loadProfile(client, user.id);

    // 4. Enforce the PRD's five-open-match cap before writing anything.
    await ensureMatchCapacity(client, user.id);

    // 5. Use the optional taunt/title, otherwise a friendly default.
    const defaultName = matchType === "ROOM"
      ? `${profile.username}'s Room`
      : `${profile.username}'s Challenge`;
    const roomName = requestedRoomName ?? defaultName;

    // 6. Private rooms get a code; public challenges are joined by match id.
    const match = matchType === "ROOM"
      ? await insertRoomMatch(client, user.id, roomName)
      : await insertMatch(client, {
        player_a: user.id,
        match_type: "PUBLIC",
        room_code: null,
        room_name: roomName,
        status: "WAITING_FOR_OPPONENT",
      });

    // 7. Every match owns its locked vault row from birth.
    try {
      await insertVault(client, match.id);
    } catch (error) {
      try {
        await deleteMatch(client, match.id);
      } catch {
        console.error(`[create-match] rollback failed for ${match.id}`);
      }
      throw error;
    }

    // 8. Return what the waiting room dialog needs to render.
    return jsonResponse({
      matchId: match.id,
      roomCode: match.room_code,
      matchType: match.match_type,
      status: match.status,
    }, 201);
  } catch (error) {
    return errorResponse(error);
  }
});
