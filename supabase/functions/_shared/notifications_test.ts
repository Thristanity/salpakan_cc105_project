import assert from "node:assert/strict";

import { DEFAULT_CHANNEL_ID } from "./fcm.ts";
import {
  chooseFirstNotification,
  drawOfferedNotification,
  MATCH_CHANNEL_ID,
  matchFinishedNotification,
  matchJoinedNotification,
  NOTIFICATION_TYPES,
  rpsPickNeededNotification,
  rpsTieNotification,
  setupLockedNotification,
  winReasonLabel,
  yourTurnNotification,
} from "./notifications.ts";

const MATCH_ID = "11111111-1111-4111-8111-111111111111";

Deno.test("the five PRD notification types are the only ones built", () => {
  assert.deepEqual([...NOTIFICATION_TYPES], [
    "match_joined",
    "rps_ready",
    "your_turn",
    "draw_offered",
    "match_finished",
  ]);
  assert.equal(MATCH_CHANNEL_ID, DEFAULT_CHANNEL_ID);
});

Deno.test("match_joined names the joiner and the room", () => {
  const withRoom = matchJoinedNotification({
    matchId: MATCH_ID,
    joinerUsername: "Maria",
    roomName: "Friday Night",
  });

  assert.equal(withRoom.title, "Opponent joined!");
  assert.equal(withRoom.body, 'Maria joined "Friday Night". Set up your formation.');
  assert.equal(withRoom.channelId, DEFAULT_CHANNEL_ID);
  assert.deepEqual(withRoom.data, { type: "match_joined", matchId: MATCH_ID });

  const withoutRoom = matchJoinedNotification({
    matchId: MATCH_ID,
    joinerUsername: "Maria",
    roomName: null,
  });
  assert.equal(withoutRoom.body, "Maria joined. Set up your formation.");
});

Deno.test("rps_ready covers setup lock-in, ties and choosing first", () => {
  const locked = setupLockedNotification({
    matchId: MATCH_ID,
    playerUsername: "Jose",
  });
  assert.equal(locked.title, "Opponent is ready");
  assert.equal(
    locked.body,
    "Jose locked in their formation. Submit your setup and RPS pick.",
  );
  assert.equal(locked.data?.type, "rps_ready");

  const tie = rpsTieNotification({ matchId: MATCH_ID, round: 2 });
  assert.equal(tie.title, "Rock-Paper-Scissors tie");
  assert.equal(tie.body, "Round 2 was a tie. Pick again to break it.");
  assert.equal(tie.data?.type, "rps_ready");

  const needPick = rpsPickNeededNotification({ matchId: MATCH_ID, round: 3 });
  assert.equal(needPick.title, "Your RPS pick is needed");
  assert.equal(
    needPick.body,
    "Your opponent picked for round 3. Pick to reveal the result.",
  );
  assert.equal(needPick.data?.type, "rps_ready");

  const choose = chooseFirstNotification(MATCH_ID);
  assert.equal(choose.title, "You won Rock-Paper-Scissors!");
  assert.equal(choose.body, "Choose who makes the first move.");
  assert.equal(choose.data?.type, "rps_ready");
});

Deno.test("your_turn explains the first move and later replies", () => {
  const first = yourTurnNotification({
    matchId: MATCH_ID,
    opponentUsername: "Jose",
    moveCount: 0,
  });
  assert.equal(first.title, "Your turn");
  assert.equal(first.body, "You move first. You have 72 hours to play.");
  assert.deepEqual(first.data, { type: "your_turn", matchId: MATCH_ID });

  const reply = yourTurnNotification({
    matchId: MATCH_ID,
    opponentUsername: "Jose",
    moveCount: 12,
  });
  assert.equal(reply.body, "Jose made move 12. You have 72 hours to reply.");
});

Deno.test("draw_offered names the player who offered", () => {
  const offer = drawOfferedNotification({
    matchId: MATCH_ID,
    offererUsername: "Jose",
  });

  assert.equal(offer.title, "Draw offered");
  assert.equal(
    offer.body,
    "Jose offered a draw. Accept or decline in the match.",
  );
  assert.deepEqual(offer.data, { type: "draw_offered", matchId: MATCH_ID });
});

Deno.test("match_finished speaks from the viewer's point of view", () => {
  const victory = matchFinishedNotification({
    matchId: MATCH_ID,
    viewerIsWinner: true,
    isDraw: false,
    winReason: "FLAG_CAPTURED",
  });
  assert.equal(victory.title, "Victory!");
  assert.equal(victory.body, "You won. The enemy flag was captured.");
  assert.equal(victory.data?.type, "match_finished");

  const defeat = matchFinishedNotification({
    matchId: MATCH_ID,
    viewerIsWinner: false,
    isDraw: false,
    winReason: "TIMEOUT",
  });
  assert.equal(defeat.title, "Defeat");
  assert.equal(defeat.body, "You lost. The 72-hour turn clock ran out.");

  const draw = matchFinishedNotification({
    matchId: MATCH_ID,
    viewerIsWinner: false,
    isDraw: true,
    winReason: "AGREEMENT",
  });
  assert.equal(draw.title, "Draw");
  assert.equal(draw.body, "The match ended in a draw. Both players agreed to a draw.");
});

Deno.test("winReasonLabel covers every stored reason and unknown values", () => {
  assert.equal(winReasonLabel("FLAG_CAPTURED"), "The enemy flag was captured.");
  assert.equal(
    winReasonLabel("FLAG_BACK_RANK"),
    "A flag reached the enemy back rank.",
  );
  assert.equal(
    winReasonLabel("PERPETUAL_5"),
    "A piece repeated the same shuttle five times.",
  );
  assert.equal(
    winReasonLabel("PERPETUAL_16"),
    "A piece repeated a 16-move chase.",
  );
  assert.equal(winReasonLabel("RESIGN"), "A player resigned.");
  assert.ok(winReasonLabel("THIRTY_MOVE_RULE").includes("30 moves"));
  assert.ok(winReasonLabel("AGREEMENT").includes("agreed"));
  assert.ok(winReasonLabel("TIMEOUT").includes("72-hour"));
  assert.ok(winReasonLabel(null).includes("match is over"));
  assert.ok(winReasonLabel("SOMETHING_ELSE").includes("match is over"));
});
