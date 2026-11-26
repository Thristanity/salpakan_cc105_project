/**
 * EDGE FUNCTION: submit-setup
 * Locks in one player's 21-piece formation plus their Round-1 RPS pick.
 * Called by lib/core/services/match_service.dart from the SetupPage lock-in dialog.
 */

import {
  createEmptyBoard,
  resolveRps,
  type RpsPick,
  validateSetup,
} from "../_shared/arbiter.ts";
import {
  ApiError,
  badRequest,
  conflict,
  errorResponse,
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
  saveVault,
  updateMatchExpecting,
  type NotificationTarget,
} from "../_shared/match_repo.ts";
import {
  clearPlayerPieces,
  completeBoardFromPartial,
  mergeSetupIntoBoard,
  normalizePlacementsForPlayer,
  opponentUuid,
  parsePlacements,
  playerUuid,
  tryBoardFromVault,
  type MatchRow,
  type VaultUpdate,
} from "../_shared/match_state.ts";
import {
  chooseFirstNotification,
  rpsTieNotification,
  setupLockedNotification,
} from "../_shared/notifications.ts";
import { createServiceClient, requireUser } from "../_shared/supabase.ts";

/** The only legal Rock-Paper-Scissors picks. */
const RPS_PICKS: readonly RpsPick[] = ["ROCK", "PAPER", "SCISSORS"];

/** Narrows an unknown request value to a legal RPS pick. */
function isRpsPick(value: unknown): value is RpsPick {
  return typeof value === "string" &&
    (RPS_PICKS as readonly string[]).includes(value);
}

/** Handler: validates the formation, persists the partial board and RPS pick. */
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
    const parsedFormation = parsePlacements(body.placements);
    if (parsedFormation.issues.length > 0) {
      throw unprocessable(
        "INVALID_SETUP",
        "Your formation is invalid.",
        { issues: parsedFormation.issues },
      );
    }
    if (!isRpsPick(body.rpsPick)) {
      throw badRequest(
        "INVALID_RPS_PICK",
        "rpsPick must be ROCK, PAPER or SCISSORS.",
      );
    }
    const rpsPick = body.rpsPick;

    // 3. Authenticate and confirm this user is a player in the match.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const profile = await loadProfile(client, user.id);
    const { match, player } = await loadMatchForUser(
      client,
      matchId,
      user.id,
    );

    // 4. Only SETUP matches accept formations, and only once per player.
    if (match.status !== "SETUP") {
      throw conflict(
        "INVALID_STATUS",
        "This match is not accepting formations right now.",
      );
    }
    const alreadyReady = player === "A"
      ? match.player_a_ready
      : match.player_b_ready;
    if (alreadyReady) {
      throw conflict(
        "ALREADY_SUBMITTED",
        "You already locked in your formation.",
      );
    }

    const opponentId = opponentUuid(match, player);
    if (opponentId === null) {
      throw conflict("INVALID_STATUS", "This match has no opponent yet.");
    }

    // 5. Delegate the 21-piece/roster/home-row rules to the seeded arbiter.
    const absolutePlacements = normalizePlacementsForPlayer(
      player,
      parsedFormation.placements,
    );
    const validation = validateSetup(player, absolutePlacements);
    if (!validation.valid) {
      throw unprocessable(
        "INVALID_SETUP",
        "Your formation breaks the setup rules.",
        { issues: validation.issues },
      );
    }

    // 6. Load the vault and write only this player's pieces into it. Clearing
    //    first keeps a retried submission idempotent.
    const vault = await loadVault(client, match.id);
    const storedBoard = tryBoardFromVault(vault.board_state) ??
      createEmptyBoard();
    const mergedBoard = mergeSetupIntoBoard(
      clearPlayerPieces(storedBoard, player),
      player,
      absolutePlacements,
    );

    const pickPatch: VaultUpdate = player === "A"
      ? { rps_a_pick: rpsPick }
      : { rps_b_pick: rpsPick };

    // 7. Persist the board first so a visible ready flag always means the
    //    formation is already stored (optimistic `updated_at` guard).
    await saveVault(
      client,
      match.id,
      { board_state: mergedBoard, ...pickPatch },
      vault.updated_at,
    );

    // 8. Mark this player ready; the guard makes a double tap a 409.
    const readyPatch = player === "A"
      ? { player_a_ready: true, rps_a_ready_round: 1 }
      : { player_b_ready: true, rps_b_ready_round: 1 };
    const readyGuard = player === "A"
      ? { player_a_ready: false }
      : { player_b_ready: false };

    const readyMatch = await updateMatchExpecting(
      client,
      match.id,
      readyPatch,
      { status: "SETUP", ...readyGuard },
    );

    if (!readyMatch) {
      throw conflict(
        "ALREADY_SUBMITTED",
        "You already locked in your formation.",
      );
    }

    // 9. When both players are ready, resolve Round 1 of Rock-Paper-Scissors.
    const bothReady = readyMatch.player_a_ready && readyMatch.player_b_ready;
    let resolvedMatch: MatchRow = readyMatch;

    if (bothReady) {
      // 9a. Re-read the vault: a visible ready flag means the pick is stored.
      const latestVault = await loadVault(client, match.id);
      const aPick = player === "A" ? rpsPick : latestVault.rps_a_pick;
      const bPick = player === "B" ? rpsPick : latestVault.rps_b_pick;

      if (!isRpsPick(aPick) || !isRpsPick(bPick)) {
        throw new ApiError(
          500,
          "MISSING_RPS_PICK",
          "Both players are ready but an RPS pick is missing.",
        );
      }

      // 9b. Let the arbiter prove the combined 42-piece board is legal.
      const latestBoard = tryBoardFromVault(latestVault.board_state);
      if (latestBoard === null) {
        throw new ApiError(
          500,
          "CORRUPT_VAULT",
          "The stored formations could not be read.",
        );
      }
      try {
        completeBoardFromPartial(latestBoard);
      } catch (error) {
        throw unprocessable(
          "INVALID_SETUP",
          "The combined formations are not legal.",
          {
            issues: [
              error instanceof Error ? error.message : "Unknown setup error.",
            ],
          },
        );
      }

      const reveal = { a_pick: aPick, b_pick: bPick, round: 1 };
      const rpsResult = resolveRps(aPick, bPick, 1);

      if (rpsResult.winner !== null) {
        // 9c. A winner picks who moves first; guard status so only one
        //     resolver can flip the match.
        const winnerUuid = playerUuid(match, rpsResult.winner);
        if (winnerUuid !== null) {
          const winnerRow = await updateMatchExpecting(
            client,
            match.id,
            {
              status: "CHOOSE_FIRST",
              rps_winner: winnerUuid,
              last_rps_reveal: reveal,
            },
            { status: "SETUP" },
          );

          if (winnerRow) {
            resolvedMatch = winnerRow;
            await notifyUsers(client, [{
              userId: winnerUuid,
              notification: chooseFirstNotification(match.id),
            }]);
          }
        }
      } else {
        // 9d. A tie starts Round 2 and tells both players to pick again.
        const tieRow = await updateMatchExpecting(
          client,
          match.id,
          { status: "RPS", rps_round: 2, last_rps_reveal: reveal },
          { status: "SETUP" },
        );

        if (tieRow) {
          resolvedMatch = tieRow;
          // Both players must pick again, so both receive the tie push.
          const tieNotifications: NotificationTarget[] = [];
          const playerAUuid = playerUuid(match, "A");
          const playerBUuid = playerUuid(match, "B");

          if (playerAUuid !== null) {
            tieNotifications.push({
              userId: playerAUuid,
              notification: rpsTieNotification({ matchId: match.id, round: 2 }),
            });
          }
          if (playerBUuid !== null) {
            tieNotifications.push({
              userId: playerBUuid,
              notification: rpsTieNotification({ matchId: match.id, round: 2 }),
            });
          }

          await notifyUsers(client, tieNotifications);
        }
      }
    } else {
      // 10. Only one side is ready, so nudge the opponent to lock theirs in.
      await notifyUsers(client, [{
        userId: opponentId,
        notification: setupLockedNotification({
          matchId: match.id,
          playerUsername: profile.username,
        }),
      }]);
    }

    // 11. Return the authoritative status so SetupPage can route onwards.
    return jsonResponse({
      matchId: match.id,
      status: resolvedMatch.status,
      playerAReady: resolvedMatch.player_a_ready,
      playerBReady: resolvedMatch.player_b_ready,
      rpsRound: resolvedMatch.rps_round,
      rpsWinnerId: resolvedMatch.rps_winner,
      lastRpsReveal: resolvedMatch.last_rps_reveal,
    });
  } catch (error) {
    return errorResponse(error);
  }
});
