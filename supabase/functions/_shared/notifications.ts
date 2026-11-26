/**
 * SHARED: Push notification builders
 * Builds the five Salpakan! FCM payloads (pure, no network or database access).
 * Used by the Edge Functions and covered by notifications_test.ts.
 */

import { DEFAULT_CHANNEL_ID, type PushNotification } from "./fcm.ts";

/** The only push events the app understands (kept in sync with PushService). */
export const NOTIFICATION_TYPES = [
  "match_joined",
  "rps_ready",
  "your_turn",
  "draw_offered",
  "match_finished",
] as const;

/** Union of the five supported notification types. */
export type NotificationType = (typeof NOTIFICATION_TYPES)[number];

/** Native Android channel created in MainActivity.kt. */
export const MATCH_CHANNEL_ID = DEFAULT_CHANNEL_ID;

/** Assembles one payload with the shared channel and routing data. */
function buildNotification(
  type: NotificationType,
  matchId: string,
  title: string,
  body: string,
): PushNotification {
  return {
    title,
    body,
    channelId: MATCH_CHANNEL_ID,
    data: { type, matchId },
  };
}

/**
 * Turns a stored `win_reason` into one friendly sentence for the endgame push.
 * Unknown values fall back to a neutral sentence instead of throwing.
 */
export function winReasonLabel(reason: string | null): string {
  switch (reason) {
    case "FLAG_CAPTURED":
      return "The enemy flag was captured.";
    case "FLAG_BACK_RANK":
      return "A flag reached the enemy back rank.";
    case "THIRTY_MOVE_RULE":
      return "30 moves without a challenge — the side with more pieces across the middle won.";
    case "PERPETUAL_5":
      return "A piece repeated the same shuttle five times.";
    case "PERPETUAL_16":
      return "A piece repeated a 16-move chase.";
    case "TIMEOUT":
      return "The 72-hour turn clock ran out.";
    case "RESIGN":
      return "A player resigned.";
    case "AGREEMENT":
      return "Both players agreed to a draw.";
    default:
      return "The match is over. Open Salpakan! to see the final board.";
  }
}

/** Payload for the creator when an opponent claims their open match. */
export function matchJoinedNotification(params: {
  readonly matchId: string;
  readonly joinerUsername: string;
  readonly roomName?: string | null;
}): PushNotification {
  const roomSuffix = params.roomName ? ` "${params.roomName}"` : "";
  return buildNotification(
    "match_joined",
    params.matchId,
    "Opponent joined!",
    `${params.joinerUsername} joined${roomSuffix}. Set up your formation.`,
  );
}

/** Payload when the opponent has locked in their formation and RPS pick. */
export function setupLockedNotification(params: {
  readonly matchId: string;
  readonly playerUsername: string;
}): PushNotification {
  return buildNotification(
    "rps_ready",
    params.matchId,
    "Opponent is ready",
    `${params.playerUsername} locked in their formation. Submit your setup and RPS pick.`,
  );
}

/** Payload after a tied Rock-Paper-Scissors round (both players are notified). */
export function rpsTieNotification(params: {
  readonly matchId: string;
  readonly round: number;
}): PushNotification {
  return buildNotification(
    "rps_ready",
    params.matchId,
    "Rock-Paper-Scissors tie",
    `Round ${params.round} was a tie. Pick again to break it.`,
  );
}

/** Payload for the player who still owes a pick in the current RPS round. */
export function rpsPickNeededNotification(params: {
  readonly matchId: string;
  readonly round: number;
}): PushNotification {
  return buildNotification(
    "rps_ready",
    params.matchId,
    "Your RPS pick is needed",
    `Your opponent picked for round ${params.round}. Pick to reveal the result.`,
  );
}

/** Payload for the RPS winner, who now chooses who moves first. */
export function chooseFirstNotification(matchId: string): PushNotification {
  return buildNotification(
    "rps_ready",
    matchId,
    "You won Rock-Paper-Scissors!",
    "Choose who makes the first move.",
  );
}

/** Payload for the player whose turn just started. */
export function yourTurnNotification(params: {
  readonly matchId: string;
  readonly opponentUsername: string;
  readonly moveCount: number;
}): PushNotification {
  const body = params.moveCount > 0
    ? `${params.opponentUsername} made move ${params.moveCount}. You have 72 hours to reply.`
    : "You move first. You have 72 hours to play.";

  return buildNotification("your_turn", params.matchId, "Your turn", body);
}

/** Payload for the opponent of the player who offered a draw. */
export function drawOfferedNotification(params: {
  readonly matchId: string;
  readonly offererUsername: string;
}): PushNotification {
  return buildNotification(
    "draw_offered",
    params.matchId,
    "Draw offered",
    `${params.offererUsername} offered a draw. Accept or decline in the match.`,
  );
}

/** Payload sent to both players when the match reaches FINISHED/CANCELLED. */
export function matchFinishedNotification(params: {
  readonly matchId: string;
  readonly viewerIsWinner: boolean;
  readonly isDraw: boolean;
  readonly winReason: string | null;
}): PushNotification {
  // 1. Title reflects the viewer's own result, not the raw winner id.
  let title = "Defeat";
  if (params.isDraw) {
    title = "Draw";
  } else if (params.viewerIsWinner) {
    title = "Victory!";
  }

  // 2. The body explains how the match ended in plain English.
  const label = winReasonLabel(params.winReason);
  const body = params.isDraw
    ? `The match ended in a draw. ${label}`
    : params.viewerIsWinner
    ? `You won. ${label}`
    : `You lost. ${label}`;

  return buildNotification("match_finished", params.matchId, title, body);
}
