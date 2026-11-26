import assert from "node:assert/strict";

import {
  applyMove,
  type Board,
  buildInitialBoard,
  checkTimeout,
  countPiecesAcrossMidpoint,
  createEmptyBoard,
  createEmptyPerpetualTracker,
  createInitialState,
  isValidMove,
  type MatchState,
  opponentOf,
  type PerpetualTracker,
  type Piece,
  type Placement,
  type PlayerId,
  type Position,
  type RankCode,
  resolveChallenge,
  resolveRps,
  ROSTER,
  rpsOutcomeFor,
  sanitizeBoard,
  validateSetup,
} from "./arbiter.ts";

function makeSetup(
  player: PlayerId,
  rows: readonly number[] = player === "A" ? [0, 1, 2] : [5, 6, 7],
): Placement[] {
  return ROSTER.map((rank, index) => ({
    rank,
    row: rows[Math.floor(index / 9)],
    col: index % 9,
  }));
}

interface TestPiece {
  readonly owner: PlayerId;
  readonly rank: RankCode;
  readonly row: number;
  readonly col: number;
  readonly id?: string;
}

interface TestStateOptions {
  readonly turn?: PlayerId;
  readonly pending?: PlayerId | null;
  readonly complete?: number;
  readonly tracker?: PerpetualTracker;
}

function makeState(
  pieces: readonly TestPiece[],
  options: TestStateOptions = {},
): MatchState {
  const board = createEmptyBoard();
  pieces.forEach((piece, index) => {
    board[piece.row][piece.col] = {
      id: piece.id ?? `${piece.owner}-${piece.rank}-${index + 1}`,
      owner: piece.owner,
      rank: piece.rank,
    };
  });

  return {
    board,
    currentTurnPlayer: options.turn ?? "A",
    status: "ACTIVE",
    result: null,
    pendingFlagWinPlayer: options.pending ?? null,
    completeMovesWithoutChallenge: options.complete ?? 0,
    perpetualTracker: options.tracker ?? createEmptyPerpetualTracker(),
    moveCount: 0,
    lastMove: null,
  };
}

function pieceAt(state: MatchState, row: number, col: number): Piece | null {
  return state.board[row][col];
}

function play(state: MatchState, from: Position, to: Position): MatchState {
  const result = applyMove(state, from, to);
  assert.equal(result.valid, true, result.error ?? "move was rejected");
  return result.state;
}

function moveBetween(
  state: MatchState,
  first: Position,
  second: Position,
): MatchState {
  const hasFirst = state.board[first.row][first.col] !== null;
  return hasFirst ? play(state, first, second) : play(state, second, first);
}

Deno.test("setup validation accepts a legal 21-piece formation for both players", () => {
  const validationA = validateSetup("A", makeSetup("A"));
  const validationB = validateSetup("B", makeSetup("B"));

  assert.equal(validationA.valid, true, JSON.stringify(validationA.issues));
  assert.equal(validationB.valid, true, JSON.stringify(validationB.issues));
  assert.equal(validationA.issues.length, 0);
  assert.equal(validationB.issues.length, 0);
});

Deno.test("setup validation rejects fewer or more than 21 pieces", () => {
  const tooFew = validateSetup("A", makeSetup("A").slice(0, 20));
  assert.equal(tooFew.valid, false);
  assert.ok(
    tooFew.issues.some((issue) => issue.code === "EXPECTED_21_PIECES"),
  );

  const tooMany = validateSetup("A", [
    ...makeSetup("A"),
    { rank: "PVT", row: 2, col: 3 },
  ]);
  assert.equal(tooMany.valid, false);
  assert.ok(
    tooMany.issues.some((issue) => issue.code === "EXPECTED_21_PIECES"),
  );
});

Deno.test("setup validation rejects duplicate coordinates", () => {
  const placements = makeSetup("A");
  placements[1] = {
    ...placements[1],
    row: placements[0].row,
    col: placements[0].col,
  };

  const validation = validateSetup("A", placements);
  assert.equal(validation.valid, false);
  assert.ok(
    validation.issues.some((issue) => issue.code === "DUPLICATE_COORDINATE"),
  );
});

Deno.test("setup validation rejects incorrect roster counts", () => {
  const placements = makeSetup("A").map((placement) =>
    placement.rank === "PVT"
      ? { ...placement, rank: "SGT" as RankCode }
      : placement
  );

  const validation = validateSetup("A", placements);
  assert.equal(validation.valid, false);
  assert.ok(
    validation.issues.some((issue) =>
      issue.code === "ROSTER_COUNT_MISMATCH" && issue.rank === "PVT"
    ),
  );
  assert.ok(
    validation.issues.some((issue) =>
      issue.code === "ROSTER_COUNT_MISMATCH" && issue.rank === "SGT"
    ),
  );
});

Deno.test("setup validation rejects pieces outside the player's home rows", () => {
  const outsideA = makeSetup("A");
  outsideA[0] = { ...outsideA[0], row: 3 };
  const validationA = validateSetup("A", outsideA);
  assert.equal(validationA.valid, false);
  assert.ok(
    validationA.issues.some((issue) => issue.code === "OUT_OF_HOME_ROWS"),
  );

  const outsideB = makeSetup("B");
  outsideB[0] = { ...outsideB[0], row: 4 };
  const validationB = validateSetup("B", outsideB);
  assert.equal(validationB.valid, false);
  assert.ok(
    validationB.issues.some((issue) => issue.code === "OUT_OF_HOME_ROWS"),
  );
});

Deno.test("setup validation rejects invalid ranks and coordinates", () => {
  const invalidRank = makeSetup("A");
  invalidRank[0] = {
    ...invalidRank[0],
    rank: "GEN" as unknown as RankCode,
  };
  const rankValidation = validateSetup("A", invalidRank);
  assert.equal(rankValidation.valid, false);
  assert.ok(
    rankValidation.issues.some((issue) => issue.code === "INVALID_RANK"),
  );

  const invalidCoordinate = makeSetup("A");
  invalidCoordinate[0] = { ...invalidCoordinate[0], row: -1 };
  const coordinateValidation = validateSetup("A", invalidCoordinate);
  assert.equal(coordinateValidation.valid, false);
  assert.ok(
    coordinateValidation.issues.some((issue) =>
      issue.code === "INVALID_COORDINATE"
    ),
  );
});

Deno.test("buildInitialBoard places 42 uniquely identified pieces", () => {
  const board = buildInitialBoard(makeSetup("A"), makeSetup("B"));
  const ids = new Set<string>();
  let countA = 0;
  let countB = 0;

  assert.equal(board.length, 8);
  assert.equal(board[0].length, 9);

  for (const row of board) {
    for (const cell of row) {
      if (cell === null) {
        continue;
      }
      ids.add(cell.id);
      if (cell.owner === "A") {
        countA += 1;
      } else {
        countB += 1;
      }
    }
  }

  assert.equal(countA, 21);
  assert.equal(countB, 21);
  assert.equal(ids.size, 42);
  assert.equal(board[0][0]?.owner, "A");
  assert.equal(board[0][0]?.rank, "5G");
  assert.equal(board[5][0]?.owner, "B");
});

Deno.test("createInitialState initializes an active match and rejects bad setups", () => {
  const state = createInitialState(makeSetup("A"), makeSetup("B"), "B");

  assert.equal(state.currentTurnPlayer, "B");
  assert.equal(state.status, "ACTIVE");
  assert.equal(state.result, null);
  assert.equal(state.pendingFlagWinPlayer, null);
  assert.equal(state.completeMovesWithoutChallenge, 0);
  assert.equal(state.moveCount, 0);
  assert.equal(state.lastMove, null);

  assert.throws(
    () => createInitialState(makeSetup("A").slice(0, 20), makeSetup("B"), "A"),
    /Expected exactly 21/,
  );
});

Deno.test("challenge matrix: higher officer defeats lower officer", () => {
  assert.equal(resolveChallenge("5G", "4G").outcome, "ATTACKER_WINS");
  assert.equal(resolveChallenge("SGT", "PVT").outcome, "ATTACKER_WINS");
  assert.equal(resolveChallenge("4G", "5G").outcome, "DEFENDER_WINS");

  const result = resolveChallenge("5G", "4G");
  assert.equal(result.flagCaptured, false);
  assert.equal(result.gameOver, false);
});

Deno.test("challenge matrix: spy defeats officers but loses to privates", () => {
  assert.equal(resolveChallenge("SPY", "5G").outcome, "ATTACKER_WINS");
  assert.equal(resolveChallenge("SPY", "SGT").outcome, "ATTACKER_WINS");
  assert.equal(resolveChallenge("SPY", "PVT").outcome, "DEFENDER_WINS");
  assert.equal(resolveChallenge("PVT", "SPY").outcome, "ATTACKER_WINS");
  assert.equal(resolveChallenge("5G", "SPY").outcome, "DEFENDER_WINS");
});

Deno.test("challenge matrix: equal ranks split and flags are captured", () => {
  const equal = resolveChallenge("CPT", "CPT");
  assert.equal(equal.outcome, "SPLIT");
  assert.equal(equal.gameOver, false);
  assert.equal(resolveChallenge("SPY", "SPY").outcome, "SPLIT");
  assert.equal(resolveChallenge("PVT", "PVT").outcome, "SPLIT");

  const flagVsFlag = resolveChallenge("FLG", "FLG");
  assert.equal(flagVsFlag.outcome, "ATTACKER_WINS");
  assert.equal(flagVsFlag.flagCaptured, true);
  assert.equal(flagVsFlag.gameOver, true);

  const privateCapturesFlag = resolveChallenge("PVT", "FLG");
  assert.equal(privateCapturesFlag.outcome, "ATTACKER_WINS");
  assert.equal(privateCapturesFlag.gameOver, true);

  const flagAttacksPrivate = resolveChallenge("FLG", "PVT");
  assert.equal(flagAttacksPrivate.outcome, "DEFENDER_WINS");
  assert.equal(flagAttacksPrivate.flagCaptured, true);
  assert.equal(flagAttacksPrivate.gameOver, true);
});

Deno.test("applyMove resolves attacker win, defender win and split on the board", () => {
  const attackerWins = makeState([
    { owner: "A", rank: "5G", row: 3, col: 0 },
    { owner: "B", rank: "4G", row: 3, col: 1 },
  ]);
  const attackerResult = applyMove(
    attackerWins,
    { row: 3, col: 0 },
    { row: 3, col: 1 },
  );
  assert.equal(attackerResult.valid, true);
  assert.equal(attackerResult.move?.outcome, "ATTACKER_WINS");
  assert.equal(attackerResult.move?.challenge, true);
  assert.equal(pieceAt(attackerResult.state, 3, 0), null);
  assert.equal(pieceAt(attackerResult.state, 3, 1)?.rank, "5G");
  assert.equal(attackerResult.state.currentTurnPlayer, "B");
  assert.equal(attackerResult.gameOver, false);

  const defenderWins = makeState([
    { owner: "A", rank: "SPY", row: 3, col: 0 },
    { owner: "B", rank: "PVT", row: 3, col: 1 },
  ]);
  const defenderResult = applyMove(
    defenderWins,
    { row: 3, col: 0 },
    { row: 3, col: 1 },
  );
  assert.equal(defenderResult.move?.outcome, "DEFENDER_WINS");
  assert.equal(pieceAt(defenderResult.state, 3, 0), null);
  assert.equal(pieceAt(defenderResult.state, 3, 1)?.owner, "B");
  assert.equal(pieceAt(defenderResult.state, 3, 1)?.rank, "PVT");

  const split = makeState([
    { owner: "A", rank: "CPT", row: 3, col: 0 },
    { owner: "B", rank: "CPT", row: 3, col: 1 },
  ]);
  const splitResult = applyMove(split, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(splitResult.move?.outcome, "SPLIT");
  assert.equal(pieceAt(splitResult.state, 3, 0), null);
  assert.equal(pieceAt(splitResult.state, 3, 1), null);
  assert.equal(splitResult.state.currentTurnPlayer, "B");
});

Deno.test("capturing the enemy flag ends the match immediately", () => {
  const state = makeState([
    { owner: "A", rank: "PVT", row: 3, col: 0 },
    { owner: "B", rank: "FLG", row: 3, col: 1 },
  ]);

  const result = applyMove(state, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(result.valid, true);
  assert.equal(result.gameOver, true);
  assert.equal(result.state.status, "FINISHED");
  assert.equal(result.result?.winner, "A");
  assert.equal(result.result?.reason, "FLAG_CAPTURED");
  assert.equal(result.result?.isDraw, false);
  assert.equal(pieceAt(result.state, 3, 1)?.owner, "A");
});

Deno.test("a flag that attacks a non-flag piece loses and ends the match", () => {
  const state = makeState([
    { owner: "A", rank: "FLG", row: 3, col: 0 },
    { owner: "B", rank: "PVT", row: 3, col: 1 },
    { owner: "B", rank: "5G", row: 7, col: 8 },
  ]);

  const result = applyMove(state, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(result.valid, true);
  assert.equal(result.gameOver, true);
  assert.equal(result.state.status, "FINISHED");
  assert.equal(result.result?.winner, "B");
  assert.equal(result.result?.reason, "FLAG_CAPTURED");
  assert.equal(result.result?.isDraw, false);
  // The attacking Flag is gone; the defender keeps the contested square.
  assert.equal(pieceAt(result.state, 3, 0), null);
  assert.equal(pieceAt(result.state, 3, 1)?.owner, "B");
  assert.equal(pieceAt(result.state, 3, 1)?.rank, "PVT");
  assert.equal(result.state.pendingFlagWinPlayer, null);
});

Deno.test("a flag attacking from the other side also finishes the match", () => {
  const state = makeState([
    { owner: "A", rank: "SPY", row: 5, col: 4 },
    { owner: "B", rank: "FLG", row: 5, col: 5 },
  ], { turn: "B" });

  const result = applyMove(state, { row: 5, col: 5 }, { row: 5, col: 4 });
  assert.equal(result.gameOver, true);
  assert.equal(result.state.status, "FINISHED");
  assert.equal(result.result?.winner, "A");
  assert.equal(result.result?.reason, "FLAG_CAPTURED");
  assert.equal(pieceAt(result.state, 5, 4)?.owner, "A");
  assert.equal(pieceAt(result.state, 5, 5), null);

  // No further moves are accepted once a flag challenge finished the match.
  const afterGame = applyMove(result.state, { row: 5, col: 4 }, { row: 5, col: 5 });
  assert.equal(afterGame.valid, false);
  assert.equal(afterGame.error, "GAME_OVER");
  assert.equal(afterGame.gameOver, true);
});

Deno.test("flag versus flag awards the challenge to the attacker", () => {
  const state = makeState([
    { owner: "A", rank: "FLG", row: 3, col: 0 },
    { owner: "B", rank: "FLG", row: 3, col: 1 },
  ]);

  const result = applyMove(state, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(result.gameOver, true);
  assert.equal(result.result?.winner, "A");
  assert.equal(result.result?.reason, "FLAG_CAPTURED");
});

Deno.test("movement validation enforces orthogonal single steps", () => {
  const state = makeState([
    { owner: "A", rank: "5G", row: 3, col: 3 },
    { owner: "A", rank: "PVT", row: 3, col: 4 },
    { owner: "B", rank: "PVT", row: 2, col: 3 },
    { owner: "B", rank: "FLG", row: 7, col: 8 },
  ]);
  const board: Board = state.board;

  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 4, col: 3 }).valid,
    true,
  );
  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 2, col: 3 }).valid,
    true,
  );

  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 4, col: 4 }).error,
    "NOT_ORTHOGONAL",
  );
  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 3, col: 5 }).error,
    "NOT_ORTHOGONAL",
  );
  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 3, col: 4 }).error,
    "FRIENDLY_OCCUPIED",
  );
  assert.equal(
    isValidMove(board, "A", { row: 0, col: 0 }, { row: -1, col: 0 }).error,
    "OUT_OF_BOUNDS",
  );
  assert.equal(
    isValidMove(board, "A", { row: 7, col: 7 }, { row: 7, col: 6 }).error,
    "NO_PIECE",
  );
  assert.equal(
    isValidMove(board, "B", { row: 3, col: 3 }, { row: 4, col: 3 }).error,
    "NOT_YOUR_PIECE",
  );
  assert.equal(
    isValidMove(board, "A", { row: 3, col: 3 }, { row: 3, col: 3 }).error,
    "SAME_SQUARE",
  );
});

Deno.test("applyMove rejects out-of-turn and post-game moves without mutating state", () => {
  const state = makeState([
    { owner: "A", rank: "5G", row: 3, col: 3 },
    { owner: "B", rank: "FLG", row: 7, col: 8 },
  ]);

  const wrongTurn = applyMove(
    state,
    { row: 3, col: 3 },
    { row: 4, col: 3 },
    { actingPlayerId: "B" },
  );
  assert.equal(wrongTurn.valid, false);
  assert.equal(wrongTurn.error, "NOT_YOUR_TURN");
  assert.equal(pieceAt(wrongTurn.state, 3, 3)?.rank, "5G");

  const finished = makeState([
    { owner: "A", rank: "5G", row: 3, col: 3 },
    { owner: "B", rank: "FLG", row: 7, col: 8 },
  ]);
  finished.status = "FINISHED";
  finished.result = {
    winner: "A",
    reason: "FLAG_CAPTURED",
    isDraw: false,
  };

  const afterGame = applyMove(
    finished,
    { row: 3, col: 3 },
    { row: 4, col: 3 },
  );
  assert.equal(afterGame.valid, false);
  assert.equal(afterGame.error, "GAME_OVER");
  assert.equal(afterGame.gameOver, true);
});

Deno.test("back-rank flag wins immediately when no enemy is adjacent", () => {
  const state = makeState([
    { owner: "A", rank: "FLG", row: 6, col: 4 },
    { owner: "B", rank: "PVT", row: 6, col: 5 },
    { owner: "B", rank: "FLG", row: 0, col: 0 },
  ]);

  const result = applyMove(state, { row: 6, col: 4 }, { row: 7, col: 4 });
  assert.equal(result.valid, true);
  assert.equal(result.gameOver, true);
  assert.equal(result.state.status, "FINISHED");
  assert.equal(result.result?.winner, "A");
  assert.equal(result.result?.reason, "FLAG_BACK_RANK");
  assert.equal(result.state.pendingFlagWinPlayer, null);
});

Deno.test("back-rank flag is pending while an enemy is adjacent", () => {
  const state = makeState([
    { owner: "A", rank: "FLG", row: 6, col: 4 },
    { owner: "B", rank: "PVT", row: 7, col: 5 },
    { owner: "B", rank: "FLG", row: 0, col: 0 },
  ]);

  const afterFlagMove = play(state, { row: 6, col: 4 }, { row: 7, col: 4 });
  assert.equal(afterFlagMove.status, "ACTIVE");
  assert.equal(afterFlagMove.result, null);
  assert.equal(afterFlagMove.pendingFlagWinPlayer, "A");
  assert.equal(afterFlagMove.currentTurnPlayer, "B");

  const afterOpponentElsewhere = play(
    afterFlagMove,
    { row: 7, col: 5 },
    { row: 6, col: 5 },
  );
  assert.equal(afterOpponentElsewhere.status, "FINISHED");
  assert.equal(afterOpponentElsewhere.result?.winner, "A");
  assert.equal(afterOpponentElsewhere.result?.reason, "FLAG_BACK_RANK");
  assert.equal(afterOpponentElsewhere.pendingFlagWinPlayer, null);
});

Deno.test("pending back-rank flag loses when the enemy captures it next turn", () => {
  const state = makeState([
    { owner: "A", rank: "FLG", row: 6, col: 4 },
    { owner: "B", rank: "PVT", row: 7, col: 3 },
    { owner: "B", rank: "FLG", row: 0, col: 0 },
  ]);

  const afterFlagMove = play(state, { row: 6, col: 4 }, { row: 7, col: 4 });
  assert.equal(afterFlagMove.pendingFlagWinPlayer, "A");

  const afterCapture = play(
    afterFlagMove,
    { row: 7, col: 3 },
    { row: 7, col: 4 },
  );
  assert.equal(afterCapture.status, "FINISHED");
  assert.equal(afterCapture.result?.winner, "B");
  assert.equal(afterCapture.result?.reason, "FLAG_CAPTURED");
  assert.equal(afterCapture.pendingFlagWinPlayer, null);
});

Deno.test("back-rank flag works symmetrically for Player B", () => {
  const state = makeState([
    { owner: "B", rank: "FLG", row: 1, col: 4 },
    { owner: "A", rank: "PVT", row: 0, col: 3 },
    { owner: "A", rank: "FLG", row: 7, col: 8 },
  ], { turn: "B" });

  const afterFlagMove = play(state, { row: 1, col: 4 }, { row: 0, col: 4 });
  assert.equal(afterFlagMove.pendingFlagWinPlayer, "B");
  assert.equal(afterFlagMove.currentTurnPlayer, "A");

  const afterOpponentElsewhere = play(
    afterFlagMove,
    { row: 0, col: 3 },
    { row: 0, col: 2 },
  );
  assert.equal(afterOpponentElsewhere.result?.winner, "B");
  assert.equal(afterOpponentElsewhere.result?.reason, "FLAG_BACK_RANK");
});

function makeMidpointRaceState(includeBOnMidpoint: boolean): MatchState {
  const pieces: TestPiece[] = [
    { owner: "A", rank: "5G", row: 4, col: 0, id: "A1" },
    { owner: "A", rank: "4G", row: 3, col: 8, id: "A2" },
    { owner: "B", rank: "5G", row: 5, col: 0, id: "B1" },
    { owner: "B", rank: "4G", row: 6, col: 8, id: "B2" },
  ];

  if (includeBOnMidpoint) {
    pieces.push({ owner: "B", rank: "SGT", row: 3, col: 0, id: "B3" });
  }

  return makeState(pieces, { turn: "A" });
}

/**
 * Plays 30 complete moves (60 half-moves) without a challenge. Two pieces per
 * side are alternated so no single piece builds a perpetual streak.
 */
function playThirtyCompleteMoves(includeBOnMidpoint: boolean): MatchState {
  let state = makeMidpointRaceState(includeBOnMidpoint);
  let aTurns = 0;
  let bTurns = 0;

  for (let ply = 0; ply < 60 && state.status === "ACTIVE"; ply += 1) {
    if (state.currentTurnPlayer === "A") {
      state = aTurns % 2 === 0
        ? moveBetween(state, { row: 4, col: 0 }, { row: 4, col: 1 })
        : moveBetween(state, { row: 3, col: 8 }, { row: 3, col: 7 });
      aTurns += 1;
    } else {
      state = bTurns % 2 === 0
        ? moveBetween(state, { row: 5, col: 0 }, { row: 5, col: 1 })
        : moveBetween(state, { row: 6, col: 8 }, { row: 6, col: 7 });
      bTurns += 1;
    }
  }

  return state;
}

Deno.test("30-move rule awards the win to the midpoint majority", () => {
  const state = playThirtyCompleteMoves(false);

  assert.equal(state.status, "FINISHED");
  assert.equal(state.moveCount, 60);
  assert.equal(state.completeMovesWithoutChallenge, 30);
  assert.equal(countPiecesAcrossMidpoint(state.board, "A"), 1);
  assert.equal(countPiecesAcrossMidpoint(state.board, "B"), 0);
  assert.equal(state.result?.winner, "A");
  assert.equal(state.result?.reason, "THIRTY_MOVE_RULE");
  assert.equal(state.result?.isDraw, false);
});

Deno.test("30-move rule is a draw when midpoint counts are tied", () => {
  const state = playThirtyCompleteMoves(true);

  assert.equal(state.status, "FINISHED");
  assert.equal(state.completeMovesWithoutChallenge, 30);
  assert.equal(countPiecesAcrossMidpoint(state.board, "A"), 1);
  assert.equal(countPiecesAcrossMidpoint(state.board, "B"), 1);
  assert.equal(state.result?.winner, null);
  assert.equal(state.result?.reason, "THIRTY_MOVE_RULE");
  assert.equal(state.result?.isDraw, true);
});

Deno.test("a challenge resets the 30-move counter and perpetual trackers", () => {
  const state = makeState([
    { owner: "A", rank: "5G", row: 3, col: 0 },
    { owner: "B", rank: "PVT", row: 3, col: 1 },
    { owner: "B", rank: "FLG", row: 0, col: 0 },
  ], { complete: 7 });

  const result = applyMove(state, { row: 3, col: 0 }, { row: 3, col: 1 });
  assert.equal(result.valid, true);
  assert.equal(result.gameOver, false);
  assert.equal(result.state.completeMovesWithoutChallenge, 0);
  assert.equal(result.state.perpetualTracker.players.A.pieceId, null);
  assert.equal(result.state.perpetualTracker.players.B.pieceId, null);
  assert.equal(result.state.perpetualTracker.noChallengeHalfMove, false);
});

function makeShuttleState(): MatchState {
  return makeState([
    { owner: "A", rank: "5G", row: 0, col: 0, id: "A1" },
    { owner: "A", rank: "4G", row: 2, col: 8, id: "A2" },
    { owner: "B", rank: "5G", row: 5, col: 0, id: "B1" },
    { owner: "B", rank: "4G", row: 6, col: 8, id: "B2" },
  ], { turn: "A" });
}

function playOpponentReply(state: MatchState, bTurns: number): MatchState {
  return bTurns % 2 === 0
    ? moveBetween(state, { row: 5, col: 0 }, { row: 5, col: 1 })
    : moveBetween(state, { row: 6, col: 8 }, { row: 6, col: 7 });
}

Deno.test("perpetual 5-move draw triggers after five shuttles", () => {
  let state = makeShuttleState();
  let bTurns = 0;

  for (let aTurn = 0; aTurn < 4; aTurn += 1) {
    state = moveBetween(state, { row: 0, col: 0 }, { row: 0, col: 1 });
    state = playOpponentReply(state, bTurns);
    bTurns += 1;
  }

  assert.equal(state.status, "ACTIVE");
  assert.equal(state.perpetualTracker.players.A.shuttleCount, 4);

  state = moveBetween(state, { row: 0, col: 0 }, { row: 0, col: 1 });

  assert.equal(state.status, "FINISHED");
  assert.equal(state.moveCount, 9);
  assert.equal(state.result?.winner, null);
  assert.equal(state.result?.reason, "PERPETUAL_5");
  assert.equal(state.result?.isDraw, true);
});

Deno.test("perpetual 16-move draw triggers on a repeating multi-square chase", () => {
  const cycle: readonly Position[] = [
    { row: 0, col: 0 },
    { row: 0, col: 1 },
    { row: 1, col: 1 },
    { row: 1, col: 0 },
  ];

  let state = makeShuttleState();
  let aTurns = 0;
  let bTurns = 0;

  while (state.status === "ACTIVE" && aTurns < 16) {
    if (state.currentTurnPlayer === "A") {
      const index = aTurns % cycle.length;
      state = play(state, cycle[index], cycle[(index + 1) % cycle.length]);
      aTurns += 1;
      if (aTurns === 15) {
        assert.equal(state.status, "ACTIVE");
      }
    } else {
      state = playOpponentReply(state, bTurns);
      bTurns += 1;
    }
  }

  assert.equal(aTurns, 16);
  assert.equal(state.status, "FINISHED");
  assert.equal(state.moveCount, 31);
  assert.equal(state.result?.winner, null);
  assert.equal(state.result?.reason, "PERPETUAL_16");
  assert.equal(state.result?.isDraw, true);
});

Deno.test("moving a different piece resets the perpetual streak", () => {
  let state = makeShuttleState();
  let bTurns = 0;

  for (let aTurn = 0; aTurn < 4; aTurn += 1) {
    state = moveBetween(state, { row: 0, col: 0 }, { row: 0, col: 1 });
    state = playOpponentReply(state, bTurns);
    bTurns += 1;
  }

  assert.equal(state.status, "ACTIVE");

  // Player A switches to its other piece, which clears A's motion tracker.
  state = play(state, { row: 2, col: 8 }, { row: 2, col: 7 });
  state = playOpponentReply(state, bTurns);
  bTurns += 1;

  for (let aTurn = 0; aTurn < 4; aTurn += 1) {
    state = moveBetween(state, { row: 0, col: 0 }, { row: 0, col: 1 });
    state = playOpponentReply(state, bTurns);
    bTurns += 1;
  }

  assert.equal(state.status, "ACTIVE");
  assert.equal(state.result, null);
  assert.equal(state.perpetualTracker.players.A.pieceId, "A1");
  assert.equal(state.perpetualTracker.players.A.shuttleCount, 4);
  assert.equal(state.perpetualTracker.players.A.ownMoveCount, 4);
});

Deno.test("RPS resolves wins, losses and ties that reset the round", () => {
  const rockWins = resolveRps("ROCK", "SCISSORS", 1);
  assert.equal(rockWins.outcome, "A_WINS");
  assert.equal(rockWins.winner, "A");
  assert.equal(rockWins.isTie, false);
  assert.equal(rockWins.picksCleared, false);
  assert.equal(rpsOutcomeFor(rockWins, "A"), "WIN");
  assert.equal(rpsOutcomeFor(rockWins, "B"), "LOSS");

  const scissorsWins = resolveRps("SCISSORS", "PAPER", 1);
  assert.equal(scissorsWins.outcome, "A_WINS");
  const rockLoss = resolveRps("ROCK", "PAPER", 2);
  assert.equal(rockLoss.outcome, "B_WINS");
  assert.equal(rockLoss.winner, "B");
  assert.equal(rockLoss.nextRound, 2);
  assert.equal(rpsOutcomeFor(rockLoss, "A"), "LOSS");
  assert.equal(rpsOutcomeFor(rockLoss, "B"), "WIN");

  const tie = resolveRps("PAPER", "PAPER", 3);
  assert.equal(tie.outcome, "TIE");
  assert.equal(tie.winner, null);
  assert.equal(tie.isTie, true);
  assert.equal(tie.round, 3);
  assert.equal(tie.nextRound, 4);
  assert.equal(tie.picksCleared, true);
  assert.equal(rpsOutcomeFor(tie, "A"), "TIE");
  assert.equal(rpsOutcomeFor(tie, "B"), "TIE");
});

Deno.test("sanitizeBoard hides enemy ranks and IDs until FINISHED", () => {
  const board = buildInitialBoard(makeSetup("A"), makeSetup("B"));
  const activeForA = sanitizeBoard(board, "A", "ACTIVE");
  let ownPieces = 0;
  let hiddenPieces = 0;

  for (const row of activeForA) {
    for (const cell of row) {
      if (cell === null) {
        continue;
      }
      if (cell.owner === "A") {
        ownPieces += 1;
        assert.notEqual(cell.rank, "UNKNOWN");
        assert.notEqual(cell.pieceId, null);
      } else {
        hiddenPieces += 1;
        assert.equal(cell.rank, "UNKNOWN");
        assert.equal(cell.pieceId, null);
      }
    }
  }

  assert.equal(ownPieces, 21);
  assert.equal(hiddenPieces, 21);
  assert.equal(activeForA[0][0]?.rank, "5G");
  assert.equal(activeForA[0][0]?.pieceId, "A-5G-1");
  assert.equal(activeForA[5][0]?.rank, "UNKNOWN");
  assert.equal(activeForA[5][0]?.pieceId, null);

  const activeForB = sanitizeBoard(board, "B", "ACTIVE");
  assert.equal(activeForB[0][0]?.rank, "UNKNOWN");
  assert.equal(activeForB[5][0]?.rank, "5G");

  assert.equal(
    sanitizeBoard(board, "A", "SETUP")[5][0]?.rank,
    "UNKNOWN",
  );
});

Deno.test("sanitizeBoard fully reveals the board when FINISHED", () => {
  const board = buildInitialBoard(makeSetup("A"), makeSetup("B"));
  const finishedForA = sanitizeBoard(board, "A", "FINISHED");

  assert.equal(finishedForA[5][0]?.rank, board[5][0]?.rank);
  assert.equal(finishedForA[5][0]?.pieceId, board[5][0]?.id);
  assert.equal(finishedForA[7][2]?.rank, board[7][2]?.rank);

  for (let row = 0; row < board.length; row += 1) {
    for (let col = 0; col < board[row].length; col += 1) {
      const original = board[row][col];
      const revealed = finishedForA[row][col];
      if (original === null) {
        assert.equal(revealed, null);
      } else {
        assert.equal(revealed?.rank, original.rank);
        assert.equal(revealed?.pieceId, original.id);
      }
    }
  }
});

Deno.test("timeout only awards the win strictly after the deadline", () => {
  const deadline = "2026-01-01T00:00:00.000Z";

  assert.equal(checkTimeout(deadline, deadline, "A"), null);
  assert.equal(
    checkTimeout(deadline, "2025-12-31T23:59:59.999Z", "B"),
    null,
  );

  const aExpired = checkTimeout(
    deadline,
    "2026-01-01T00:00:00.001Z",
    "A",
  );
  assert.equal(aExpired?.winner, "B");
  assert.equal(aExpired?.reason, "TIMEOUT");
  assert.equal(aExpired?.isDraw, false);

  const bExpired = checkTimeout(
    new Date(deadline),
    Date.parse("2026-01-02T00:00:00.000Z"),
    "B",
  );
  assert.equal(bExpired?.winner, "A");

  assert.equal(checkTimeout("not-a-date", deadline, "A"), null);
});

Deno.test("midpoint counting and opponent helper follow the board orientation", () => {
  const board: Board = createEmptyBoard();
  board[4][0] = { id: "A-1", owner: "A", rank: "5G" };
  board[3][1] = { id: "A-2", owner: "A", rank: "PVT" };
  board[3][2] = { id: "B-1", owner: "B", rank: "5G" };
  board[6][0] = { id: "B-2", owner: "B", rank: "PVT" };

  assert.equal(countPiecesAcrossMidpoint(board, "A"), 1);
  assert.equal(countPiecesAcrossMidpoint(board, "B"), 1);
  assert.equal(opponentOf("A"), "B");
  assert.equal(opponentOf("B"), "A");
});

Deno.test("applyMove does not mutate the incoming state", () => {
  const state = makeState([
    { owner: "A", rank: "5G", row: 3, col: 3 },
    { owner: "B", rank: "PVT", row: 3, col: 4 },
    { owner: "B", rank: "FLG", row: 0, col: 8 },
  ]);

  const boardBefore = JSON.stringify(state.board);
  const trackerBefore = JSON.stringify(state.perpetualTracker);
  const result = applyMove(state, { row: 3, col: 3 }, { row: 4, col: 3 });

  assert.equal(result.valid, true);
  assert.equal(JSON.stringify(state.board), boardBefore);
  assert.equal(JSON.stringify(state.perpetualTracker), trackerBefore);
  assert.notEqual(result.state.board, state.board);
  assert.equal(state.lastMove, null);
  assert.equal(result.state.lastMove?.moveNumber, 1);
  assert.equal(result.state.lastMove?.outcome, "MOVED");
});
