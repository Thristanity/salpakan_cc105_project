import assert from "node:assert/strict";

import {
  applyMove,
  type Board,
  buildInitialBoard,
  createEmptyBoard,
  type MoveRecord,
  type RankCode,
  ROSTER,
  type SanitizedBoard,
} from "./arbiter.ts";
import {
  activeStateFromBoard,
  boardFromVault,
  buildPlayerView,
  buildRevealedView,
  capturedEnemyCount,
  capturedOwn,
  clearPlayerPieces,
  completeBoardFromPartial,
  isParticipant,
  type MatchPrivateRow,
  type MatchRow,
  matchStateFromRows,
  matchUpdateForMove,
  mergeSetupIntoBoard,
  normalizePlacementsForPlayer,
  opponentUuid,
  parsePlacements,
  type PlayerViewRow,
  playerIdForUser,
  playerUuid,
  tryBoardFromVault,
  turnDeadlineFrom,
  VaultStateError,
  vaultUpdateFor,
} from "./match_state.ts";

const MATCH_ID = "11111111-1111-4111-8111-111111111111";
const PLAYER_A = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const PLAYER_B = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";

/** Builds a valid `matches` row with test defaults. */
function makeMatch(overrides: Partial<MatchRow> = {}): MatchRow {
  return {
    id: MATCH_ID,
    room_code: null,
    room_name: "Test Room",
    match_type: "ROOM",
    player_a: PLAYER_A,
    player_b: PLAYER_B,
    status: "ACTIVE",
    player_a_ready: true,
    player_b_ready: true,
    rps_round: 1,
    rps_a_ready_round: 1,
    rps_b_ready_round: 1,
    rps_winner: PLAYER_A,
    last_rps_reveal: null,
    current_turn_id: PLAYER_A,
    turn_deadline: "2026-01-04T00:00:00.000Z",
    draw_offered_by: null,
    winner_id: null,
    win_reason: null,
    move_count: 0,
    created_at: "2026-01-01T00:00:00.000Z",
    updated_at: "2026-01-01T00:00:00.000Z",
    ...overrides,
  };
}

/** Builds a valid `matches_private` row with test defaults. */
function makeVault(overrides: Partial<MatchPrivateRow> = {}): MatchPrivateRow {
  return {
    match_id: MATCH_ID,
    board_state: null,
    rps_a_pick: null,
    rps_b_pick: null,
    pending_flag_win_player: null,
    complete_moves_no_challenge: 0,
    perpetual_tracker: {},
    updated_at: "2026-01-01T00:00:00.000Z",
    ...overrides,
  };
}

/** The 21-piece formation the editor sends, normalized to rows 0..2. */
function normalizedSetup(): Array<
  { rank: RankCode; row: number; col: number }
> {
  return ROSTER.map((rank, index) => ({
    rank,
    row: Math.floor(index / 9),
    col: index % 9,
  }));
}

/** Removes one piece by id so captured-piece math can be exercised. */
function removePiece(board: Board, pieceId: string): Board {
  return board.map((row) =>
    row.map((cell) => (cell !== null && cell.id === pieceId ? null : cell))
  );
}

/** Builds a legal 42-piece board for both players. */
function initialBoard(): Board {
  return buildInitialBoard(
    normalizePlacementsForPlayer("A", normalizedSetup()),
    normalizePlacementsForPlayer("B", normalizedSetup()),
  );
}

Deno.test("parsePlacements accepts 21 normalized pieces", () => {
  const result = parsePlacements(normalizedSetup());

  assert.deepEqual(result.issues, []);
  assert.equal(result.placements.length, 21);
  assert.deepEqual(result.placements[0], { rank: "5G", row: 0, col: 0 });
});

Deno.test("parsePlacements rejects bad counts, rows, duplicates and ranks", () => {
  const tooFew = parsePlacements(normalizedSetup().slice(0, 20));
  assert.ok(tooFew.issues.some((issue) => issue.includes("exactly 21")));

  const wrongRow = parsePlacements(
    normalizedSetup().map((piece, index) =>
      index === 0 ? { ...piece, row: 3 } : piece
    ),
  );
  assert.ok(wrongRow.issues.some((issue) => issue.includes("normalized row")));

  const duplicate = parsePlacements(
    normalizedSetup().map((piece, index) =>
      index === 1 ? { ...piece, row: 0, col: 0 } : piece
    ),
  );
  assert.ok(duplicate.issues.some((issue) => issue.includes("duplicates")));

  const badRank = parsePlacements(
    normalizedSetup().map((piece, index) =>
      index === 0 ? { ...piece, rank: "GEN" as RankCode } : piece
    ),
  );
  assert.ok(badRank.issues.some((issue) => issue.includes("unknown rank")));

  assert.equal(parsePlacements("nope").placements.length, 0);
});

Deno.test("normalizePlacementsForPlayer offsets only Player B", () => {
  const placements = parsePlacements(normalizedSetup()).placements;

  const forA = normalizePlacementsForPlayer("A", placements);
  const forB = normalizePlacementsForPlayer("B", placements);

  assert.equal(forA[0].row, 0);
  assert.equal(forA[20].row, 2);
  assert.equal(forB[0].row, 5);
  assert.equal(forB[20].row, 7);
  assert.equal(forB[20].col, 2);
});

Deno.test("mergeSetupIntoBoard and completeBoardFromPartial build a legal board", () => {
  const placements = parsePlacements(normalizedSetup()).placements;
  const withA = mergeSetupIntoBoard(
    createEmptyBoard(),
    "A",
    normalizePlacementsForPlayer("A", placements),
  );
  const withBoth = mergeSetupIntoBoard(
    withA,
    "B",
    normalizePlacementsForPlayer("B", placements),
  );

  assert.equal(withBoth[0][0]?.id, "A-5G-1");
  assert.equal(withBoth[5][0]?.id, "B-5G-1");

  const complete = completeBoardFromPartial(withBoth);
  assert.equal(complete[0][0]?.owner, "A");
  assert.equal(complete[7][0]?.owner, "B");
  assert.equal(capturedOwn(complete, "A").length, 0);
  assert.equal(capturedOwn(complete, "B").length, 0);
});

Deno.test("mergeSetupIntoBoard refuses to overwrite an occupied square", () => {
  const placements = parsePlacements(normalizedSetup()).placements;
  const occupied = mergeSetupIntoBoard(
    createEmptyBoard(),
    "A",
    normalizePlacementsForPlayer("A", placements),
  );

  assert.throws(
    () =>
      mergeSetupIntoBoard(
        occupied,
        "A",
        normalizePlacementsForPlayer("A", placements),
      ),
    VaultStateError,
  );
});

Deno.test("clearPlayerPieces removes only that player", () => {
  const cleared = clearPlayerPieces(initialBoard(), "B");

  assert.equal(capturedOwn(cleared, "A").length, 0);
  assert.equal(capturedOwn(cleared, "B").length, 21);
  assert.equal(cleared[0][0]?.owner, "A");
  assert.equal(cleared[5][0], null);
});

Deno.test("tryBoardFromVault is lenient while boardFromVault is strict", () => {
  assert.equal(tryBoardFromVault(null), null);
  assert.equal(tryBoardFromVault([]), null);
  assert.equal(tryBoardFromVault({}), null);
  assert.equal(tryBoardFromVault([[null]]), null);

  const empty = tryBoardFromVault(createEmptyBoard());
  assert.ok(empty);
  assert.equal(empty.length, 8);
  assert.equal(empty[0].length, 9);

  const partial = clearPlayerPieces(initialBoard(), "B");
  const parsedPartial = tryBoardFromVault(partial);
  assert.ok(parsedPartial);
  assert.equal(parsedPartial[0][0]?.rank, "5G");
  assert.equal(parsedPartial[5][0], null);

  const broken = createEmptyBoard();
  (broken[0] as unknown[])[0] = { id: "A-1", owner: "A", rank: "NOPE" };
  assert.equal(tryBoardFromVault(broken), null);

  assert.throws(() => boardFromVault(null), VaultStateError);
  assert.throws(() => boardFromVault(broken), VaultStateError);
});

Deno.test("player helpers map UUIDs to A and B", () => {
  const match = makeMatch();

  assert.equal(playerIdForUser(match, PLAYER_A), "A");
  assert.equal(playerIdForUser(match, PLAYER_B), "B");
  assert.equal(playerIdForUser(match, MATCH_ID), null);
  assert.equal(playerIdForUser(match, null), null);
  assert.equal(playerUuid(match, "A"), PLAYER_A);
  assert.equal(playerUuid(match, "B"), PLAYER_B);
  assert.equal(opponentUuid(match, "A"), PLAYER_B);
  assert.equal(isParticipant(match, PLAYER_B), true);
  assert.equal(isParticipant(match, MATCH_ID), false);
});

Deno.test("turnDeadlineFrom adds exactly 72 hours", () => {
  assert.equal(
    turnDeadlineFrom(new Date("2026-01-01T00:00:00.000Z")),
    "2026-01-04T00:00:00.000Z",
  );
  assert.equal(
    turnDeadlineFrom("2026-03-01T12:30:00.000Z"),
    "2026-03-04T12:30:00.000Z",
  );
});

Deno.test("captured lists and enemy counts are derived from the board", () => {
  const board = initialBoard();
  const fullView = buildPlayerView(makeMatch(), "A", board, null, "ACTIVE");

  assert.deepEqual(fullView.captured_own, []);
  assert.equal(fullView.captured_enemy_count, 0);

  // A split removes one piece from each side.
  const afterSplit = removePiece(removePiece(board, "A-CPT-1"), "B-CPT-1");

  assert.deepEqual(capturedOwn(afterSplit, "A"), [
    { pieceId: "A-CPT-1", rank: "CPT" },
  ]);
  assert.deepEqual(capturedOwn(afterSplit, "B"), [
    { pieceId: "B-CPT-1", rank: "CPT" },
  ]);
  assert.equal(capturedEnemyCount(afterSplit, "A"), 1);
  assert.equal(capturedEnemyCount(afterSplit, "B"), 1);
});

Deno.test("buildPlayerView hides enemy ranks until FINISHED", () => {
  const board = initialBoard();
  const match = makeMatch();
  const move: MoveRecord = {
    moveNumber: 1,
    player: "A",
    from: { row: 3, col: 0 },
    to: { row: 3, col: 1 },
    outcome: "MOVED",
    challenge: false,
    attackerPieceId: "A-5G-1",
    defenderPieceId: null,
  };

  const activeView = buildPlayerView(match, "A", board, move, "ACTIVE");
  const activeBoard = activeView.board_view as SanitizedBoard;

  assert.equal(activeBoard[0][0]?.rank, "5G");
  assert.equal(activeBoard[0][0]?.pieceId, "A-5G-1");
  assert.equal(activeBoard[5][0]?.rank, "UNKNOWN");
  assert.equal(activeBoard[5][0]?.pieceId, null);
  assert.equal(activeView.last_move_summary?.moved_by, PLAYER_A);
  assert.deepEqual(activeView.last_move_summary?.from, { row: 3, col: 0 });

  const setupView = buildPlayerView(match, "B", board, null, "SETUP");
  const setupBoard = setupView.board_view as SanitizedBoard;
  assert.equal(setupBoard[0][0]?.rank, "UNKNOWN");
  assert.equal(setupBoard[5][0]?.rank, "5G");
  assert.equal(setupView.last_move_summary, null);

  const finishedView = buildPlayerView(match, "A", board, move, "FINISHED");
  const finishedBoard = finishedView.board_view as SanitizedBoard;
  assert.equal(finishedBoard[5][0]?.rank, "5G");
  assert.equal(finishedBoard[5][0]?.pieceId, "B-5G-1");
});

Deno.test("matchStateFromRows restores turn, pending flag and tracker", () => {
  const tracker = {
    noChallengeHalfMove: true,
    players: {
      A: {
        pieceId: "A-5G-1",
        ownMoveCount: 2,
        shuttleCount: 1,
        lastFrom: { row: 0, col: 0 },
        lastTo: { row: 0, col: 1 },
        path: [{ row: 0, col: 0 }, { row: 0, col: 1 }],
      },
      B: {
        pieceId: null,
        ownMoveCount: 0,
        shuttleCount: 0,
        lastFrom: null,
        lastTo: null,
        path: [],
      },
    },
  };

  const match = makeMatch({ current_turn_id: PLAYER_B, move_count: 5 });
  const vault = makeVault({
    board_state: initialBoard(),
    pending_flag_win_player: PLAYER_A,
    complete_moves_no_challenge: 4,
    perpetual_tracker: tracker,
  });

  const state = matchStateFromRows(match, vault);
  assert.equal(state.currentTurnPlayer, "B");
  assert.equal(state.pendingFlagWinPlayer, "A");
  assert.equal(state.moveCount, 5);
  assert.equal(state.completeMovesWithoutChallenge, 4);
  assert.equal(state.perpetualTracker.players.A.ownMoveCount, 2);
  assert.equal(state.status, "ACTIVE");

  assert.throws(
    () => matchStateFromRows(match, makeVault({ board_state: null })),
    VaultStateError,
  );
});

Deno.test("buildRevealedView survives an empty or partial pre-game board", () => {
  const finished = makeMatch({
    status: "FINISHED",
    winner_id: PLAYER_B,
    win_reason: "RESIGN",
  });
  const existing: PlayerViewRow = {
    match_id: MATCH_ID,
    player_id: PLAYER_A,
    board_view: [],
    last_move_summary: null,
    captured_own: [],
    captured_enemy_count: 0,
    updated_at: "2026-01-01T00:00:00.000Z",
  };

  // 1. No board at all: keep whatever the view already had, never throw.
  const emptyReveal = buildRevealedView(finished, "A", null, existing);
  assert.deepEqual(emptyReveal.board_view, []);
  assert.equal(emptyReveal.captured_enemy_count, 0);
  assert.equal(emptyReveal.last_move_summary, null);

  // 2. A partial board (only A submitted) reveals just those pieces.
  const partial = clearPlayerPieces(initialBoard(), "B");
  const partialReveal = buildRevealedView(finished, "A", partial, null);
  const partialCells = partialReveal.board_view as SanitizedBoard;
  assert.equal(partialCells[0][0]?.rank, "5G");
  assert.equal(partialCells[5][0], null);

  // 3. A complete board reveals enemy ranks because the match is over.
  const completeReveal = buildRevealedView(finished, "A", initialBoard(), null);
  const completeCells = completeReveal.board_view as SanitizedBoard;
  assert.equal(completeCells[5][0]?.rank, "5G");
  assert.equal(completeCells[5][0]?.pieceId, "B-5G-1");
});

Deno.test("vaultUpdateFor maps the pending flag back to a UUID", () => {
  const match = makeMatch();
  const state = matchStateFromRows(
    match,
    makeVault({
      board_state: initialBoard(),
      pending_flag_win_player: PLAYER_B,
      complete_moves_no_challenge: 3,
    }),
  );

  const update = vaultUpdateFor(state, match);
  assert.equal(update.pending_flag_win_player, PLAYER_B);
  assert.equal(update.complete_moves_no_challenge, 3);
  assert.equal(update.board_state?.length, 8);
  assert.equal(update.rps_a_pick, undefined);
});

Deno.test("matchUpdateForMove stores the next turn or the final result", () => {
  const emptyBoard = createEmptyBoard();
  emptyBoard[3][0] = { id: "A-PVT-1", owner: "A", rank: "PVT" };
  emptyBoard[3][1] = { id: "B-FLG-1", owner: "B", rank: "FLG" };
  const state = activeStateFromBoard(emptyBoard, "A");

  // 1. A normal move hands the turn to the opponent with a fresh 72h clock.
  const moved = applyMove(state, { row: 3, col: 0 }, { row: 2, col: 0 });
  assert.equal(moved.valid, true);

  const activeUpdate = matchUpdateForMove(
    moved.state,
    makeMatch(),
    new Date("2026-01-01T00:00:00.000Z"),
  );
  assert.equal(activeUpdate.status, "ACTIVE");
  assert.equal(activeUpdate.current_turn_id, PLAYER_B);
  assert.equal(activeUpdate.turn_deadline, "2026-01-04T00:00:00.000Z");
  assert.equal(activeUpdate.winner_id, null);
  assert.equal(activeUpdate.draw_offered_by, null);

  // 2. Capturing the flag finishes the match and clears the clock.
  const finished = applyMove(state, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(finished.gameOver, true);

  const finishedUpdate = matchUpdateForMove(
    finished.state,
    makeMatch(),
    new Date("2026-01-01T00:00:00.000Z"),
  );
  assert.equal(finishedUpdate.status, "FINISHED");
  assert.equal(finishedUpdate.winner_id, PLAYER_A);
  assert.equal(finishedUpdate.win_reason, "FLAG_CAPTURED");
  assert.equal(finishedUpdate.current_turn_id, null);
  assert.equal(finishedUpdate.turn_deadline, null);
  assert.equal(finishedUpdate.move_count, 1);
});

Deno.test("activeStateFromBoard starts a clean ACTIVE match", () => {
  const state = activeStateFromBoard(initialBoard(), "B");

  assert.equal(state.status, "ACTIVE");
  assert.equal(state.currentTurnPlayer, "B");
  assert.equal(state.result, null);
  assert.equal(state.pendingFlagWinPlayer, null);
  assert.equal(state.moveCount, 0);
  assert.equal(state.lastMove, null);
  assert.equal(state.perpetualTracker.players.A.pieceId, null);
});
