/**
 * EDGE FUNCTION: submit-rps
 * Records one hidden Rock-Paper-Scissors pick for the current tiebreak round.
 * Called by lib/core/services/match_service.dart while MatchPage shows RPS.
 */

import {
  type RpsPick,
  resolveRps,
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
} from "../_shared/http.ts";
import {
  loadMatch,
  loadMatchForUser,
  loadVault,
  notifyUsers,
  saveVault,
  updateMatchExpecting,
  type NotificationTarget,
} from "../_shared/match_repo.ts";
import {
  opponentUuid,
  playerUuid,
  type MatchRow,
} from "../_shared/match_state.ts";
import {
  chooseFirstNotification,
  rpsPickNeededNotification,
  rpsTieNotification,
} from "../_shared/notifications.ts";
import { createServiceClient, requireUser } from "../_shared/supabase.ts";

/** The only legal Rock-Paper-Scissors picks. */
const RPS_PICKS: readonly RpsPick[] = ["ROCK", "PAPER", "SCISSORS"];

/** Narrows an unknown request value to a legal RPS pick. */
function isRpsPick(value: unknown): value is RpsPick {
  return typeof value === "string" &&
    (RPS_PICKS as readonly string[]).includes(value);
}

/** Builds the "pick again" pushes for both players after a tie. */
function tieNotifications(
  match: MatchRow,
  round: number,
): NotificationTarget[] {
  const targets: NotificationTarget[] = [];
  const playerAUuid = playerUuid(match, "A");
  const playerBUuid = playerUuid(match, "B");

  if (playerAUuid !== null) {
    targets.push({
      userId: playerAUuid,
      notification: rpsTieNotification({ matchId: match.id, round }),
    });
  }
  if (playerBUuid !== null) {
    targets.push({
      userId: playerBUuid,
      notification: rpsTieNotification({ matchId: match.id, round }),
    });
  }

  return targets;
}

/** Handler: stores the hidden pick, then resolves the round when both are in. */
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
    if (!isRpsPick(body.pick)) {
      throw badRequest(
        "INVALID_RPS_PICK",
        "pick must be ROCK, PAPER or SCISSORS.",
      );
    }
    const pick = body.pick;

    // 3. Authenticate and confirm this user is a player in the match.
    const client = createServiceClient();
    const user = await requireUser(client, req);
    const { match, player } = await loadMatchForUser(
      client,
      matchId,
      user.id,
    );

    // 4. Only tiebreak rounds accept picks; Round 1 arrives with the setup.
    if (match.status !== "RPS" || match.rps_round < 2) {
      throw conflict(
        "INVALID_STATUS",
        "This match is not waiting for an RPS pick right now.",
      );
    }
    const currentRound = match.rps_round;
    const myReadyRound = player === "A"
      ? match.rps_a_ready_round
      : match.rps_b_ready_round;

    if (myReadyRound >= currentRound) {
      throw conflict(
        "RPS_ALREADY_PICKED",
        "You already picked for this round.",
      );
    }

    const opponentId = opponentUuid(match, player);
    if (opponentId === null) {
      throw conflict("INVALID_STATUS", "This match has no opponent yet.");
    }

    // 5. Store the hidden pick in the vault (optimistic `updated_at` guard).
    const vault = await loadVault(client, match.id);
    await saveVault(
      client,
      match.id,
      player === "A"
        ? { rps_a_pick: pick }
        : { rps_b_pick: pick },
      vault.updated_at,
    );

    // 6. Mark this player's pick as received for the current round.
    const readyPatch = player === "A"
      ? { rps_a_ready_round: currentRound }
      : { rps_b_ready_round: currentRound };
    const readyGuard = player === "A"
      ? { rps_a_ready_round: match.rps_a_ready_round }
      : { rps_b_ready_round: match.rps_b_ready_round };

    const markedMatch = await updateMatchExpecting(
      client,
      match.id,
      readyPatch,
      { status: "RPS", rps_round: currentRound, ...readyGuard },
    );

    if (!markedMatch) {
      throw conflict(
        "CONCURRENT_UPDATE",
        "The match changed while you were picking. Try again.",
      );
    }

    // 7. Re-read both rows: a visible ready round means the pick is stored.
    const refreshedMatch = await loadMatch(client, match.id);
    const refreshedVault = await loadVault(client, match.id);
    const aReady = refreshedMatch.rps_a_ready_round >= currentRound;
    const bReady = refreshedMatch.rps_b_ready_round >= currentRound;
    const aPick = refreshedVault.rps_a_pick;
    const bPick = refreshedVault.rps_b_pick;
    const bothReady = aReady && bReady;

    if (bothReady && (!isRpsPick(aPick) || !isRpsPick(bPick))) {
      throw new ApiError(
        500,
        "MISSING_RPS_PICK",
        "Both players picked but a stored pick is missing.",
      );
    }

    let resolvedMatch: MatchRow = refreshedMatch;

    if (bothReady && isRpsPick(aPick) && isRpsPick(bPick)) {
      // 8. Resolve this round. The status/round guard means only one resolver
      //    can flip the match, so pushes are sent exactly once.
      const reveal = { a_pick: aPick, b_pick: bPick, round: currentRound };
      const rpsResult = resolveRps(aPick, bPick, currentRound);

      if (rpsResult.winner !== null) {
        const winnerUuid = playerUuid(refreshedMatch, rpsResult.winner);
        if (winnerUuid !== null) {
          const winnerRow = await updateMatchExpecting(
            client,
            match.id,
            {
              status: "CHOOSE_FIRST",
              rps_winner: winnerUuid,
              last_rps_reveal: reveal,
            },
            { status: "RPS", rps_round: currentRound },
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
        const nextRound = currentRound + 1;
        const tieRow = await updateMatchExpecting(
          client,
          match.id,
          { rps_round: nextRound, last_rps_reveal: reveal },
          { status: "RPS", rps_round: currentRound },
        );

        if (tieRow) {
          resolvedMatch = tieRow;
          await notifyUsers(client, tieNotifications(refreshedMatch, nextRound));
        }
      }
    } else {
      // 9. Only this player has picked, so ask the opponent to choose.
      await notifyUsers(client, [{
        userId: opponentId,
        notification: rpsPickNeededNotification({
          matchId: match.id,
          round: currentRound,
        }),
      }]);
    }

    // 10. Return the authoritative status so MatchPage can route onwards.
    return jsonResponse({
      matchId: match.id,
      status: resolvedMatch.status,
      rpsRound: resolvedMatch.rps_round,
      rpsWinnerId: resolvedMatch.rps_winner,
      lastRpsReveal: resolvedMatch.last_rps_reveal,
    });
  } catch (error) {
    return errorResponse(error);
  }
});
