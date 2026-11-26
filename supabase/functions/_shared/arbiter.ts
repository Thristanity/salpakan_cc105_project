/**
 * Salpakan (Game of the Generals) - Pure Software Arbiter
 *
 * This module is deliberately dependency-free: no Supabase, network, Deno APIs
 * or framework imports. Every state-changing Edge Function must delegate the
 * authoritative rules to this file.
 *
 * Persistence mapping (see docs/SUPABASE_SCHEMA.md):
 *   matches_private.board_state                 -> MatchState.board
 *   matches_private.pending_flag_win_player     -> MatchState.pendingFlagWinPlayer
 *   matches_private.complete_moves_no_challenge -> MatchState.completeMovesWithoutChallenge
 *   matches_private.perpetual_tracker           -> MatchState.perpetualTracker
 *   matches.current_turn_id                     -> MatchState.currentTurnPlayer
 *   matches.move_count                          -> MatchState.moveCount
 *   matches.status / winner_id / win_reason     -> MatchState.status / MatchState.result
 */

export const BOARD_ROWS = 8;
export const BOARD_COLS = 9;

export type PlayerId = "A" | "B";

export type RankCode =
  | "5G"
  | "4G"
  | "3G"
  | "2G"
  | "1G"
  | "COL"
  | "LTC"
  | "MAJ"
  | "CPT"
  | "1LT"
  | "2LT"
  | "SGT"
  | "PVT"
  | "SPY"
  | "FLG";

/** Exact roster for one player (21 pieces). */
export const ROSTER: readonly RankCode[] = Object.freeze([
  "5G",
  "4G",
  "3G",
  "2G",
  "1G",
  "COL",
  "LTC",
  "MAJ",
  "CPT",
  "1LT",
  "2LT",
  "SGT",
  "PVT",
  "PVT",
  "PVT",
  "PVT",
  "PVT",
  "PVT",
  "SPY",
  "SPY",
  "FLG",
]);

export const ROSTER_COUNTS: Readonly<Record<RankCode, number>> = Object.freeze({
  "5G": 1,
  "4G": 1,
  "3G": 1,
  "2G": 1,
  "1G": 1,
  COL: 1,
  LTC: 1,
  MAJ: 1,
  CPT: 1,
  "1LT": 1,
  "2LT": 1,
  SGT: 1,
  PVT: 6,
  SPY: 2,
  FLG: 1,
});

/** Officers compare by this value; SPY and FLG are handled by explicit rules. */
export const RANK_VALUES: Readonly<Record<RankCode, number>> = Object.freeze({
  "5G": 14,
  "4G": 13,
  "3G": 12,
  "2G": 11,
  "1G": 10,
  COL: 9,
  LTC: 8,
  MAJ: 7,
  CPT: 6,
  "1LT": 5,
  "2LT": 4,
  SGT: 3,
  PVT: 2,
  SPY: 0,
  FLG: 0,
});

export const HOME_ROWS: Readonly<Record<PlayerId, readonly number[]>> = Object
  .freeze({
    A: Object.freeze([0, 1, 2]),
    B: Object.freeze([5, 6, 7]),
  });

export const OPPONENT_BACK_RANK: Readonly<Record<PlayerId, number>> = Object
  .freeze({
    A: 7,
    B: 0,
  });

export interface Position {
  readonly row: number;
  readonly col: number;
}

export interface Piece {
  readonly id: string;
  readonly owner: PlayerId;
  readonly rank: RankCode;
}

export type Cell = Piece | null;
export type Board = Cell[][];

export interface Placement {
  readonly rank: RankCode;
  readonly row: number;
  readonly col: number;
}

export type SetupIssueCode =
  | "EXPECTED_21_PIECES"
  | "INVALID_RANK"
  | "INVALID_COORDINATE"
  | "OUT_OF_HOME_ROWS"
  | "DUPLICATE_COORDINATE"
  | "ROSTER_COUNT_MISMATCH";

export interface SetupIssue {
  readonly code: SetupIssueCode;
  readonly message: string;
  readonly index?: number;
  readonly rank?: RankCode;
}

export interface SetupValidationResult {
  readonly valid: boolean;
  readonly issues: readonly SetupIssue[];
}

export class SetupValidationError extends Error {
  readonly issues: readonly SetupIssue[];

  constructor(issues: readonly SetupIssue[]) {
    super(issues.map((issue) => issue.message).join(" "));
    this.name = "SetupValidationError";
    this.issues = issues;
  }
}

export function isRankCode(value: unknown): value is RankCode {
  return (
    typeof value === "string" &&
    Object.prototype.hasOwnProperty.call(ROSTER_COUNTS, value)
  );
}

export function opponentOf(player: PlayerId): PlayerId {
  return player === "A" ? "B" : "A";
}

export function inBounds(position: Position): boolean {
  return (
    Number.isInteger(position.row) &&
    Number.isInteger(position.col) &&
    position.row >= 0 &&
    position.row < BOARD_ROWS &&
    position.col >= 0 &&
    position.col < BOARD_COLS
  );
}

export function positionsEqual(a: Position, b: Position): boolean {
  return a.row === b.row && a.col === b.col;
}

export function createEmptyBoard(): Board {
  return Array.from(
    { length: BOARD_ROWS },
    () => Array<Cell>(BOARD_COLS).fill(null),
  );
}

export function cloneBoard(board: Board): Board {
  return board.map((row) =>
    row.map((cell) => (cell === null ? null : { ...cell }))
  );
}

export function hasCrossedMidpoint(player: PlayerId, row: number): boolean {
  return player === "A" ? row >= 4 : row <= 3;
}

/**
 * Validates one player's absolute placement list. Player A may only use rows
 * 0-2; Player B may only use rows 5-7. Saved formations normalized to rows 0-2
 * must be offset by the Edge Function before calling this.
 */
export function validateSetup(
  player: PlayerId,
  placements: readonly Placement[],
): SetupValidationResult {
  const issues: SetupIssue[] = [];

  if (placements.length !== 21) {
    issues.push({
      code: "EXPECTED_21_PIECES",
      message:
        `Expected exactly 21 pieces for Player ${player}, received ${placements.length}.`,
    });
  }

  const homeRows = new Set(HOME_ROWS[player]);
  const seenCoordinates = new Set<string>();
  const actualCounts = new Map<RankCode, number>();

  placements.forEach((placement, index) => {
    if (!isRankCode(placement.rank)) {
      issues.push({
        code: "INVALID_RANK",
        index,
        message: `Placement ${index} has invalid rank "${
          String(placement.rank)
        }".`,
      });
    } else {
      actualCounts.set(
        placement.rank,
        (actualCounts.get(placement.rank) ?? 0) + 1,
      );
    }

    if (!inBounds({ row: placement.row, col: placement.col })) {
      issues.push({
        code: "INVALID_COORDINATE",
        index,
        message:
          `Placement ${index} has out-of-bounds or non-integer coordinates (${
            String(placement.row)
          }, ${String(placement.col)}).`,
      });
      return;
    }

    if (!homeRows.has(placement.row)) {
      issues.push({
        code: "OUT_OF_HOME_ROWS",
        index,
        message: `Placement ${index} (${
          String(placement.rank)
        }) is outside Player ${player}'s home rows ${
          HOME_ROWS[player].join(", ")
        }.`,
      });
    }

    const key = `${placement.row},${placement.col}`;
    if (seenCoordinates.has(key)) {
      issues.push({
        code: "DUPLICATE_COORDINATE",
        index,
        message: `Placement ${index} duplicates coordinate (${key}).`,
      });
    } else {
      seenCoordinates.add(key);
    }
  });

  for (
    const [rank, expected] of Object.entries(ROSTER_COUNTS) as Array<
      [RankCode, number]
    >
  ) {
    const actual = actualCounts.get(rank) ?? 0;
    if (actual !== expected) {
      issues.push({
        code: "ROSTER_COUNT_MISMATCH",
        rank,
        message: `Expected ${expected} ${rank} piece(s), found ${actual}.`,
      });
    }
  }

  return { valid: issues.length === 0, issues };
}

/**
 * Builds the authoritative 8x9 board from two validated setups. Throws a
 * SetupValidationError containing every issue when either side is illegal.
 */
export function buildInitialBoard(
  setupA: readonly Placement[],
  setupB: readonly Placement[],
): Board {
  const validationA = validateSetup("A", setupA);
  const validationB = validateSetup("B", setupB);
  const issues = [...validationA.issues, ...validationB.issues];

  if (issues.length > 0) {
    throw new SetupValidationError(issues);
  }

  const board = createEmptyBoard();
  placeSetup(board, "A", setupA);
  placeSetup(board, "B", setupB);
  return board;
}

function placeSetup(
  board: Board,
  player: PlayerId,
  placements: readonly Placement[],
): void {
  const occurrences = new Map<RankCode, number>();

  for (const placement of placements) {
    const occurrence = (occurrences.get(placement.rank) ?? 0) + 1;
    occurrences.set(placement.rank, occurrence);

    board[placement.row][placement.col] = {
      id: `${player}-${placement.rank}-${occurrence}`,
      owner: player,
      rank: placement.rank,
    };
  }
}

export type ChallengeOutcome =
  | "ATTACKER_WINS"
  | "DEFENDER_WINS"
  | "SPLIT";

export type MoveOutcome = "MOVED" | ChallengeOutcome;

export interface ChallengeResolution {
  readonly outcome: ChallengeOutcome;
  /** True when a Flag piece was eliminated by this challenge. */
  readonly flagCaptured: boolean;
  /**
   * True whenever a Flag is involved in the challenge. Losing the Flag ends the
   * match immediately with `FLAG_CAPTURED`, including when the Flag itself was
   * the attacker (the defender's owner wins).
   */
  readonly gameOver: boolean;
}

function isOfficer(rank: RankCode): boolean {
  return rank !== "SPY" && rank !== "FLG" && RANK_VALUES[rank] >= 3;
}

/**
 * Resolves a challenge in the order required by docs/GAME_ENGINE_SPEC.md:
 * Flag-vs-Flag, equal rank, Flag defender, Flag attacker, Spy/Private,
 * Spy/officer, then rank value.
 */
export function resolveChallenge(
  attacker: RankCode,
  defender: RankCode,
): ChallengeResolution {
  if (attacker === "FLG" && defender === "FLG") {
    return { outcome: "ATTACKER_WINS", flagCaptured: true, gameOver: true };
  }

  if (attacker === defender) {
    return { outcome: "SPLIT", flagCaptured: false, gameOver: false };
  }

  if (defender === "FLG") {
    return { outcome: "ATTACKER_WINS", flagCaptured: true, gameOver: true };
  }

  if (attacker === "FLG") {
    // A Flag may never challenge an enemy piece: the Flag is eliminated and the
    // defender's owner wins immediately (docs/GAME_ENGINE_SPEC.md §3).
    return { outcome: "DEFENDER_WINS", flagCaptured: true, gameOver: true };
  }

  if (attacker === "SPY" && defender === "PVT") {
    return { outcome: "DEFENDER_WINS", flagCaptured: false, gameOver: false };
  }

  if (attacker === "PVT" && defender === "SPY") {
    return { outcome: "ATTACKER_WINS", flagCaptured: false, gameOver: false };
  }

  if (attacker === "SPY" && isOfficer(defender)) {
    return { outcome: "ATTACKER_WINS", flagCaptured: false, gameOver: false };
  }

  if (defender === "SPY" && isOfficer(attacker)) {
    return { outcome: "DEFENDER_WINS", flagCaptured: false, gameOver: false };
  }

  return RANK_VALUES[attacker] > RANK_VALUES[defender]
    ? { outcome: "ATTACKER_WINS", flagCaptured: false, gameOver: false }
    : { outcome: "DEFENDER_WINS", flagCaptured: false, gameOver: false };
}

export type MoveError =
  | "GAME_OVER"
  | "OUT_OF_BOUNDS"
  | "NO_PIECE"
  | "NOT_YOUR_PIECE"
  | "NOT_YOUR_TURN"
  | "SAME_SQUARE"
  | "NOT_ORTHOGONAL"
  | "FRIENDLY_OCCUPIED";

export interface MoveValidation {
  readonly valid: boolean;
  readonly error: MoveError | null;
}

function validMove(): MoveValidation {
  return { valid: true, error: null };
}

function invalidMove(error: MoveError): MoveValidation {
  return { valid: false, error };
}

/**
 * UI/arbiter-side legality for a single step. This only validates movement;
 * turn ownership and game-over state are enforced by applyMove.
 */
export function isValidMove(
  board: Board,
  player: PlayerId,
  from: Position,
  to: Position,
): MoveValidation {
  if (!inBounds(from) || !inBounds(to)) {
    return invalidMove("OUT_OF_BOUNDS");
  }

  if (positionsEqual(from, to)) {
    return invalidMove("SAME_SQUARE");
  }

  const attacker = board[from.row][from.col];
  if (attacker === null) {
    return invalidMove("NO_PIECE");
  }

  if (attacker.owner !== player) {
    return invalidMove("NOT_YOUR_PIECE");
  }

  const rowDelta = Math.abs(to.row - from.row);
  const colDelta = Math.abs(to.col - from.col);
  if (rowDelta + colDelta !== 1) {
    return invalidMove("NOT_ORTHOGONAL");
  }

  const defender = board[to.row][to.col];
  if (defender !== null && defender.owner === player) {
    return invalidMove("FRIENDLY_OCCUPIED");
  }

  return validMove();
}

export interface MotionTracker {
  pieceId: string | null;
  ownMoveCount: number;
  shuttleCount: number;
  lastFrom: Position | null;
  lastTo: Position | null;
  path: Position[];
}

export interface PerpetualTracker {
  /**
   * Parity of the current run of challenge-free half-moves. It lives inside the
   * jsonb tracker so complete_moves_no_challenge can be reconstructed exactly.
   */
  noChallengeHalfMove: boolean;
  players: Record<PlayerId, MotionTracker>;
}

function createEmptyMotionTracker(): MotionTracker {
  return {
    pieceId: null,
    ownMoveCount: 0,
    shuttleCount: 0,
    lastFrom: null,
    lastTo: null,
    path: [],
  };
}

export function createEmptyPerpetualTracker(): PerpetualTracker {
  return {
    noChallengeHalfMove: false,
    players: {
      A: createEmptyMotionTracker(),
      B: createEmptyMotionTracker(),
    },
  };
}

function cloneMotionTracker(tracker: MotionTracker): MotionTracker {
  return {
    pieceId: tracker.pieceId,
    ownMoveCount: tracker.ownMoveCount,
    shuttleCount: tracker.shuttleCount,
    lastFrom: tracker.lastFrom === null ? null : { ...tracker.lastFrom },
    lastTo: tracker.lastTo === null ? null : { ...tracker.lastTo },
    path: tracker.path.map((position) => ({ ...position })),
  };
}

export function clonePerpetualTracker(
  tracker: PerpetualTracker,
): PerpetualTracker {
  return {
    noChallengeHalfMove: tracker.noChallengeHalfMove,
    players: {
      A: cloneMotionTracker(tracker.players.A),
      B: cloneMotionTracker(tracker.players.B),
    },
  };
}

function updateMotionTracker(
  tracker: MotionTracker,
  piece: Piece,
  from: Position,
  to: Position,
): void {
  if (tracker.pieceId !== piece.id) {
    tracker.pieceId = piece.id;
    tracker.ownMoveCount = 1;
    tracker.shuttleCount = 1;
    tracker.lastFrom = { ...from };
    tracker.lastTo = { ...to };
    tracker.path = [{ ...from }, { ...to }];
    return;
  }

  const reversed = tracker.lastFrom !== null &&
    tracker.lastTo !== null &&
    positionsEqual(from, tracker.lastTo) &&
    positionsEqual(to, tracker.lastFrom);

  tracker.shuttleCount = reversed ? tracker.shuttleCount + 1 : 1;
  tracker.ownMoveCount += 1;
  tracker.lastFrom = { ...from };
  tracker.lastTo = { ...to };
  tracker.path.push({ ...to });

  // Keep the starting square plus the 16 most recent destinations.
  if (tracker.path.length > 17) {
    tracker.path.splice(0, tracker.path.length - 17);
  }
}

function positionKey(position: Position): string {
  return `${position.row},${position.col}`;
}

function hasRepeatingCycle(
  path: readonly Position[],
  minimumMoves: number,
): boolean {
  if (path.length < minimumMoves + 1) {
    return false;
  }

  const recent = path.slice(-(minimumMoves + 1));
  const distinctSquares = new Set(recent.map(positionKey));
  if (distinctSquares.size <= 2) {
    return false;
  }

  const maximumPeriod = Math.floor(recent.length / 2);
  for (let period = 2; period <= maximumPeriod; period += 1) {
    let repeats = true;
    for (let index = period; index < recent.length; index += 1) {
      if (!positionsEqual(recent[index], recent[index - period])) {
        repeats = false;
        break;
      }
    }
    if (repeats) {
      return true;
    }
  }

  return false;
}

function detectPerpetualDraw(
  tracker: MotionTracker,
): "PERPETUAL_5" | "PERPETUAL_16" | null {
  if (tracker.shuttleCount >= 5) {
    return "PERPETUAL_5";
  }
  if (tracker.ownMoveCount >= 16 && hasRepeatingCycle(tracker.path, 16)) {
    return "PERPETUAL_16";
  }
  return null;
}

export type MatchStatus = "ACTIVE" | "FINISHED";

export type WinReason =
  | "FLAG_CAPTURED"
  | "FLAG_BACK_RANK"
  | "THIRTY_MOVE_RULE"
  | "PERPETUAL_5"
  | "PERPETUAL_16"
  | "TIMEOUT";

export interface GameResult {
  readonly winner: PlayerId | null;
  readonly reason: WinReason;
  readonly isDraw: boolean;
}

export interface MoveRecord {
  readonly moveNumber: number;
  readonly player: PlayerId;
  readonly from: Position;
  readonly to: Position;
  readonly outcome: MoveOutcome;
  readonly challenge: boolean;
  readonly attackerPieceId: string;
  readonly defenderPieceId: string | null;
}

export interface MatchState {
  board: Board;
  currentTurnPlayer: PlayerId;
  status: MatchStatus;
  result: GameResult | null;
  pendingFlagWinPlayer: PlayerId | null;
  completeMovesWithoutChallenge: number;
  perpetualTracker: PerpetualTracker;
  moveCount: number;
  lastMove: MoveRecord | null;
}

export interface ApplyMoveOptions {
  /** Optional authenticated actor; rejects the move when it is not their turn. */
  readonly actingPlayerId?: PlayerId;
}

export interface MoveResult {
  readonly state: MatchState;
  readonly valid: boolean;
  readonly error: MoveError | null;
  readonly move: MoveRecord | null;
  readonly result: GameResult | null;
  readonly gameOver: boolean;
}

export function createInitialState(
  setupA: readonly Placement[],
  setupB: readonly Placement[],
  firstPlayer: PlayerId,
): MatchState {
  return {
    board: buildInitialBoard(setupA, setupB),
    currentTurnPlayer: firstPlayer,
    status: "ACTIVE",
    result: null,
    pendingFlagWinPlayer: null,
    completeMovesWithoutChallenge: 0,
    perpetualTracker: createEmptyPerpetualTracker(),
    moveCount: 0,
    lastMove: null,
  };
}

export function countPiecesAcrossMidpoint(
  board: Board,
  player: PlayerId,
): number {
  let count = 0;
  for (let row = 0; row < BOARD_ROWS; row += 1) {
    for (let col = 0; col < BOARD_COLS; col += 1) {
      const piece = board[row][col];
      if (
        piece !== null &&
        piece.owner === player &&
        hasCrossedMidpoint(player, row)
      ) {
        count += 1;
      }
    }
  }
  return count;
}

function isOpponentBackRank(player: PlayerId, row: number): boolean {
  return row === OPPONENT_BACK_RANK[player];
}

/**
 * The spec checks the three in-bounds orthogonal squares (left, right and the
 * inward square facing the opponent). The square "in front" on the back rank is
 * off the board, so at most three neighbours are relevant.
 */
function hasOrthogonallyAdjacentEnemy(
  board: Board,
  position: Position,
  player: PlayerId,
): boolean {
  const neighbours: readonly Position[] = [
    { row: position.row - 1, col: position.col },
    { row: position.row + 1, col: position.col },
    { row: position.row, col: position.col - 1 },
    { row: position.row, col: position.col + 1 },
  ];

  return neighbours.some((neighbour) => {
    if (!inBounds(neighbour)) {
      return false;
    }
    const piece = board[neighbour.row][neighbour.col];
    return piece !== null && piece.owner !== player;
  });
}

function invalidMoveResult(state: MatchState, error: MoveError): MoveResult {
  return {
    state,
    valid: false,
    error,
    move: null,
    result: state.result,
    gameOver: state.status === "FINISHED" || state.result !== null,
  };
}

/**
 * Authoritative move resolution. Returns a new state and never mutates the
 * input. Precedence after a move: flag capture, pending back-rank win,
 * back-rank placement, perpetual draw, 30-move rule.
 */
export function applyMove(
  state: MatchState,
  from: Position,
  to: Position,
  options: ApplyMoveOptions = {},
): MoveResult {
  if (state.status === "FINISHED" || state.result !== null) {
    return invalidMoveResult(state, "GAME_OVER");
  }

  const player = state.currentTurnPlayer;
  if (
    options.actingPlayerId !== undefined &&
    options.actingPlayerId !== player
  ) {
    return invalidMoveResult(state, "NOT_YOUR_TURN");
  }

  const validation = isValidMove(state.board, player, from, to);
  if (!validation.valid) {
    return invalidMoveResult(state, validation.error ?? "NO_PIECE");
  }

  const attacker = state.board[from.row][from.col];
  if (attacker === null) {
    return invalidMoveResult(state, "NO_PIECE");
  }

  const defender = state.board[to.row][to.col];
  const challenge = defender !== null;
  const resolution = defender === null
    ? null
    : resolveChallenge(attacker.rank, defender.rank);

  const board = cloneBoard(state.board);
  board[from.row][from.col] = null;

  if (resolution === null || resolution.outcome === "ATTACKER_WINS") {
    board[to.row][to.col] = attacker;
  } else if (resolution.outcome === "DEFENDER_WINS") {
    board[to.row][to.col] = defender;
  } else {
    board[to.row][to.col] = null;
  }

  const moveNumber = state.moveCount + 1;
  const move: MoveRecord = {
    moveNumber,
    player,
    from: { ...from },
    to: { ...to },
    outcome: resolution === null ? "MOVED" : resolution.outcome,
    challenge,
    attackerPieceId: attacker.id,
    defenderPieceId: defender === null ? null : defender.id,
  };

  // At most the flag's origin (now empty) and its left/right neighbours can be
  // occupied on the back rank.
  const backRankArrival = resolution === null &&
    attacker.rank === "FLG" &&
    isOpponentBackRank(player, to.row);
  const backRankContested = backRankArrival &&
    hasOrthogonallyAdjacentEnemy(board, to, player);

  let pending = state.pendingFlagWinPlayer;
  let result: GameResult | null = null;

  if (resolution !== null && resolution.gameOver) {
    // A Flag challenge always ends the match. Whoever still has a Flag wins:
    // the attacker wins by capturing/beating a Flag, otherwise the defender's
    // owner wins because the attacking Flag was eliminated.
    const winner = resolution.outcome === "ATTACKER_WINS"
      ? player
      : opponentOf(player);
    result = { winner, reason: "FLAG_CAPTURED", isDraw: false };
    pending = null;
  } else if (pending !== null && pending !== player) {
    result = { winner: pending, reason: "FLAG_BACK_RANK", isDraw: false };
    pending = null;
  } else if (backRankArrival) {
    if (backRankContested) {
      pending = player;
    } else {
      result = { winner: player, reason: "FLAG_BACK_RANK", isDraw: false };
      pending = null;
    }
  }

  let completeMoves = state.completeMovesWithoutChallenge;
  let tracker = clonePerpetualTracker(state.perpetualTracker);

  if (challenge) {
    completeMoves = 0;
    tracker = createEmptyPerpetualTracker();
  } else {
    updateMotionTracker(tracker.players[player], attacker, from, to);
    if (tracker.noChallengeHalfMove) {
      completeMoves += 1;
      tracker.noChallengeHalfMove = false;
    } else {
      tracker.noChallengeHalfMove = true;
    }
  }

  // A contested back-rank flag takes priority over endgame draw counters: the
  // pending win is resolved on the opponent's next move.
  if (result === null && !challenge && !backRankArrival) {
    const perpetual = detectPerpetualDraw(tracker.players[player]);
    if (perpetual !== null) {
      result = { winner: null, reason: perpetual, isDraw: true };
      pending = null;
    } else if (completeMoves >= 30) {
      const countA = countPiecesAcrossMidpoint(board, "A");
      const countB = countPiecesAcrossMidpoint(board, "B");
      result = {
        winner: countA === countB ? null : (countA > countB ? "A" : "B"),
        reason: "THIRTY_MOVE_RULE",
        isDraw: countA === countB,
      };
      pending = null;
    }
  }

  const finished = result !== null;
  const nextState: MatchState = {
    board,
    currentTurnPlayer: finished ? player : opponentOf(player),
    status: finished ? "FINISHED" : "ACTIVE",
    result,
    pendingFlagWinPlayer: pending,
    completeMovesWithoutChallenge: completeMoves,
    perpetualTracker: tracker,
    moveCount: moveNumber,
    lastMove: move,
  };

  return {
    state: nextState,
    valid: true,
    error: null,
    move,
    result,
    gameOver: finished,
  };
}

export type DateInput = Date | string | number;

function toEpochMs(value: DateInput): number {
  if (value instanceof Date) {
    return value.getTime();
  }
  if (typeof value === "number") {
    return value;
  }
  return Date.parse(value);
}

/**
 * Claims a timeout only when the clock is strictly past the deadline. Invalid
 * dates never grant a win.
 */
export function checkTimeout(
  turnDeadline: DateInput,
  now: DateInput,
  currentTurnPlayer: PlayerId,
): GameResult | null {
  const deadlineMs = toEpochMs(turnDeadline);
  const nowMs = toEpochMs(now);

  if (!Number.isFinite(deadlineMs) || !Number.isFinite(nowMs)) {
    return null;
  }

  if (nowMs > deadlineMs) {
    return {
      winner: opponentOf(currentTurnPlayer),
      reason: "TIMEOUT",
      isDraw: false,
    };
  }

  return null;
}

export type RpsPick = "ROCK" | "PAPER" | "SCISSORS";
export type RpsOutcome = "A_WINS" | "B_WINS" | "TIE";

export interface RpsResult {
  readonly outcome: RpsOutcome;
  readonly winner: PlayerId | null;
  readonly isTie: boolean;
  readonly round: number;
  readonly nextRound: number;
  readonly picksCleared: boolean;
}

const RPS_BEATS: Readonly<Record<RpsPick, RpsPick>> = Object.freeze({
  ROCK: "SCISSORS",
  PAPER: "ROCK",
  SCISSORS: "PAPER",
});

/**
 * Resolves one hidden RPS round. A tie clears both picks and advances the
 * round; a win leaves the round unchanged.
 */
export function resolveRps(
  aPick: RpsPick,
  bPick: RpsPick,
  round = 1,
): RpsResult {
  const safeRound = Number.isInteger(round) && round > 0 ? round : 1;

  if (aPick === bPick) {
    return {
      outcome: "TIE",
      winner: null,
      isTie: true,
      round: safeRound,
      nextRound: safeRound + 1,
      picksCleared: true,
    };
  }

  if (RPS_BEATS[aPick] === bPick) {
    return {
      outcome: "A_WINS",
      winner: "A",
      isTie: false,
      round: safeRound,
      nextRound: safeRound,
      picksCleared: false,
    };
  }

  return {
    outcome: "B_WINS",
    winner: "B",
    isTie: false,
    round: safeRound,
    nextRound: safeRound,
    picksCleared: false,
  };
}

export function rpsOutcomeFor(
  result: RpsResult,
  player: PlayerId,
): "WIN" | "LOSS" | "TIE" {
  if (result.isTie) {
    return "TIE";
  }
  return result.winner === player ? "WIN" : "LOSS";
}

export type MatchLifecycleStatus =
  | "WAITING_FOR_OPPONENT"
  | "SETUP"
  | "RPS"
  | "CHOOSE_FIRST"
  | "ACTIVE"
  | "FINISHED"
  | "CANCELLED";

export interface SanitizedPiece {
  readonly owner: PlayerId;
  readonly rank: RankCode | "UNKNOWN";
  readonly pieceId: string | null;
}

export type SanitizedCell = SanitizedPiece | null;
export type SanitizedBoard = SanitizedCell[][];

/**
 * Builds the fog-of-war board for player_views. Enemy ranks and piece IDs are
 * strictly "UNKNOWN"/null until the match is FINISHED, at which point the full
 * board is revealed.
 */
export function sanitizeBoard(
  board: Board,
  viewer: PlayerId,
  status: MatchLifecycleStatus,
): SanitizedBoard {
  const revealAll = status === "FINISHED";

  return board.map((row) =>
    row.map((cell) => {
      if (cell === null) {
        return null;
      }

      if (revealAll || cell.owner === viewer) {
        return {
          owner: cell.owner,
          rank: cell.rank,
          pieceId: cell.id,
        };
      }

      return {
        owner: cell.owner,
        rank: "UNKNOWN",
        pieceId: null,
      };
    })
  );
}
