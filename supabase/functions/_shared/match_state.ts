/**
 * SHARED: Match state mapping
 * Converts database rows to arbiter states and back, builds fog-of-war views.
 * Pure module (arbiter.ts only) used by every Edge Function and by its tests.
 */

import {
  BOARD_COLS,
  BOARD_ROWS,
  buildInitialBoard,
  createEmptyBoard,
  createEmptyPerpetualTracker,
  isRankCode,
  opponentOf,
  ROSTER,
  sanitizeBoard,
  type Board,
  type GameResult,
  type MatchLifecycleStatus,
  type MatchState,
  type MotionTracker,
  type MoveRecord,
  type PerpetualTracker,
  type Placement,
  type PlayerId,
  type Position,
  type RankCode,
  type SanitizedBoard,
  type WinReason,
} from "./arbiter.ts";

/** Statuses that still occupy one of the five open-match slots. */
export const OPEN_MATCH_STATUSES: readonly MatchLifecycleStatus[] = Object.freeze([
  "WAITING_FOR_OPPONENT",
  "SETUP",
  "RPS",
  "CHOOSE_FIRST",
  "ACTIVE",
]);

/** Hours a player may hold the turn before the opponent can claim a timeout. */
export const TURN_HOURS = 72;

/** One board cell hidden from the opponent (true rank stays in the vault). */
export interface CapturedPiece {
  readonly pieceId: string;
  readonly rank: RankCode;
}

/** Public summary shown on the LastMoveBanner; `moved_by` is a profile UUID. */
export interface LastMoveSummary {
  readonly from: Position;
  readonly to: Position;
  readonly outcome: string;
  readonly moved_by: string;
}

/** `{ a_pick, b_pick, round }` stored in `matches.last_rps_reveal`. */
export interface RpsReveal {
  readonly a_pick: string;
  readonly b_pick: string;
  readonly round: number;
}

/** The `matches` row as the Edge Functions read it (service role). */
export interface MatchRow {
  readonly id: string;
  readonly room_code: string | null;
  readonly room_name: string | null;
  readonly match_type: "ROOM" | "PUBLIC";
  readonly player_a: string;
  readonly player_b: string | null;
  readonly status: MatchLifecycleStatus;
  readonly player_a_ready: boolean;
  readonly player_b_ready: boolean;
  readonly rps_round: number;
  readonly rps_a_ready_round: number;
  readonly rps_b_ready_round: number;
  readonly rps_winner: string | null;
  readonly last_rps_reveal: RpsReveal | null;
  readonly current_turn_id: string | null;
  readonly turn_deadline: string | null;
  readonly draw_offered_by: string | null;
  readonly winner_id: string | null;
  readonly win_reason: string | null;
  readonly move_count: number;
  readonly created_at: string;
  readonly updated_at: string;
}

/** The `matches_private` row; `board_state` stays `unknown` until parsed. */
export interface MatchPrivateRow {
  readonly match_id: string;
  readonly board_state: unknown;
  readonly rps_a_pick: string | null;
  readonly rps_b_pick: string | null;
  readonly pending_flag_win_player: string | null;
  readonly complete_moves_no_challenge: number;
  readonly perpetual_tracker: unknown;
  readonly updated_at: string;
}

/** The `player_views` row as stored in Postgres. */
export interface PlayerViewRow {
  readonly match_id: string;
  readonly player_id: string;
  readonly board_view: readonly unknown[];
  readonly last_move_summary: LastMoveSummary | null;
  readonly captured_own: readonly CapturedPiece[];
  readonly captured_enemy_count: number;
  readonly updated_at: string;
}

/** The payload upserted into `player_views` after every state change. */
export interface PlayerViewPayload {
  readonly match_id: string;
  readonly player_id: string;
  readonly board_view: SanitizedBoard | readonly unknown[];
  readonly last_move_summary: LastMoveSummary | null;
  readonly captured_own: readonly CapturedPiece[];
  readonly captured_enemy_count: number;
}

/** Columns written back to the vault; omitted keys stay untouched. */
export interface VaultUpdate {
  board_state?: Board;
  rps_a_pick?: string | null;
  rps_b_pick?: string | null;
  pending_flag_win_player?: string | null;
  complete_moves_no_challenge?: number;
  perpetual_tracker?: PerpetualTracker;
}

/** Columns written back to `matches` after an accepted move. */
export interface MatchUpdate {
  status: MatchLifecycleStatus;
  move_count: number;
  current_turn_id: string | null;
  turn_deadline: string | null;
  winner_id: string | null;
  win_reason: string | null;
  draw_offered_by: string | null;
}

/** Raised when the vault contents are missing or shaped incorrectly. */
export class VaultStateError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "VaultStateError";
  }
}

/** Narrows an unknown value to the arbiter's "A" | "B" player id. */
export function isPlayerId(value: unknown): value is PlayerId {
  return value === "A" || value === "B";
}

/**
 * Maps a profile UUID to "A" or "B" for this match, or null when the user is
 * not one of the two players.
 */
export function playerIdForUser(
  match: MatchRow,
  userId: string | null | undefined,
): PlayerId | null {
  // 1. Ignore missing ids so callers can pass `current_turn_id` directly.
  if (!userId) {
    return null;
  }

  // 2. Player A is always the creator; player B joins later.
  if (match.player_a === userId) {
    return "A";
  }
  if (match.player_b !== null && match.player_b === userId) {
    return "B";
  }

  return null;
}

/** Returns the profile UUID behind "A" or "B" (null before B joins). */
export function playerUuid(match: MatchRow, player: PlayerId): string | null {
  return player === "A" ? match.player_a : match.player_b;
}

/** True when the signed-in user is one of the two match players. */
export function isParticipant(match: MatchRow, userId: string): boolean {
  return playerIdForUser(match, userId) !== null;
}

/** Returns the profile UUID of the opponent of the given player. */
export function opponentUuid(match: MatchRow, player: PlayerId): string | null {
  return playerUuid(match, opponentOf(player));
}

/** Adds the 72-hour turn window to an ISO timestamp and returns ISO again. */
export function turnDeadlineFrom(now: Date | string): string {
  // 1. Normalise both Date objects and ISO strings to epoch milliseconds.
  const startMs = now instanceof Date ? now.getTime() : Date.parse(now);

  // 2. The deadline is a fixed 72 hours after the turn starts.
  return new Date(startMs + TURN_HOURS * 60 * 60 * 1000).toISOString();
}

/** Result of validating the player's 21 normalized placements. */
export interface PlacementParseResult {
  readonly placements: Placement[];
  readonly issues: string[];
}

/**
 * Validates the JSON placements sent by the FormationEditor. Rows must be
 * normalized to 0..2; Player B is offset later by `normalizePlacementsForPlayer`.
 */
export function parsePlacements(value: unknown): PlacementParseResult {
  // 1. A non-array payload cannot be repaired, so fail immediately.
  if (!Array.isArray(value)) {
    return {
      placements: [],
      issues: ["placements must be an array of 21 pieces."],
    };
  }

  const issues: string[] = [];
  const placements: Placement[] = [];
  const seenSquares = new Set<string>();

  // 2. Exactly 21 pieces are required for a legal formation.
  if (value.length !== 21) {
    issues.push(`Expected exactly 21 placements, received ${value.length}.`);
  }

  // 3. Check every entry: rank, integer coordinates, normalized rows, duplicates.
  value.forEach((item, index) => {
    if (typeof item !== "object" || item === null || Array.isArray(item)) {
      issues.push(`Placement ${index} must be an object with rank, row and col.`);
      return;
    }

    const record = item as Record<string, unknown>;
    const rank = record.rank;
    const row = record.row;
    const col = record.col;

    if (!isRankCode(rank)) {
      issues.push(`Placement ${index} has an unknown rank.`);
      return;
    }

    if (
      typeof row !== "number" || !Number.isInteger(row) ||
      typeof col !== "number" || !Number.isInteger(col)
    ) {
      issues.push(`Placement ${index} needs integer row and col values.`);
      return;
    }

    if (row < 0 || row > 2) {
      issues.push(`Placement ${index} must use a normalized row between 0 and 2.`);
      return;
    }

    if (col < 0 || col >= BOARD_COLS) {
      issues.push(
        `Placement ${index} column must be between 0 and ${BOARD_COLS - 1}.`,
      );
      return;
    }

    const squareKey = `${row},${col}`;
    if (seenSquares.has(squareKey)) {
      issues.push(`Placement ${index} duplicates square (${squareKey}).`);
      return;
    }
    seenSquares.add(squareKey);
    placements.push({ rank, row, col });
  });

  return { placements, issues };
}

/**
 * Converts normalized rows (0..2) into absolute board rows: Player A keeps
 * rows 0-2 and Player B is shifted down by five to rows 5-7.
 */
export function normalizePlacementsForPlayer(
  player: PlayerId,
  placements: readonly Placement[],
): Placement[] {
  const rowOffset = player === "A" ? 0 : 5;
  return placements.map((placement) => ({
    rank: placement.rank,
    row: placement.row + rowOffset,
    col: placement.col,
  }));
}

/**
 * Leniently parses `matches_private.board_state`. Returns null for empty or
 * malformed values so pre-game resigns can still reveal a partial board.
 */
export function tryBoardFromVault(value: unknown): Board | null {
  // 1. The vault must contain an 8-row array; anything else is unusable here.
  if (!Array.isArray(value) || value.length !== BOARD_ROWS) {
    return null;
  }

  const board = createEmptyBoard();

  // 2. Every row needs nine cells that are either null or a valid piece.
  for (let row = 0; row < BOARD_ROWS; row += 1) {
    const rowValue = value[row];
    if (!Array.isArray(rowValue) || rowValue.length !== BOARD_COLS) {
      return null;
    }

    for (let col = 0; col < BOARD_COLS; col += 1) {
      const cellValue = rowValue[col];
      if (cellValue === null) {
        board[row][col] = null;
        continue;
      }

      if (
        typeof cellValue !== "object" || cellValue === null ||
        Array.isArray(cellValue)
      ) {
        return null;
      }

      const piece = cellValue as Record<string, unknown>;
      const id = piece.id;
      const owner = piece.owner;
      const rank = piece.rank;

      if (typeof id !== "string" || id.length === 0) {
        return null;
      }
      if (owner !== "A" && owner !== "B") {
        return null;
      }
      if (!isRankCode(rank)) {
        return null;
      }

      board[row][col] = { id, owner, rank };
    }
  }

  return board;
}

/** Strict vault parse used by functions that need a complete board. */
export function boardFromVault(value: unknown): Board {
  const board = tryBoardFromVault(value);
  if (board === null) {
    throw new VaultStateError("The stored board is missing or malformed.");
  }
  return board;
}

/** Collects one player's pieces from a board as absolute placements. */
export function placementsFromBoard(
  board: Board,
  player: PlayerId,
): Placement[] {
  const placements: Placement[] = [];

  // 1. Walk the board row-major so the id order stays deterministic.
  for (let row = 0; row < BOARD_ROWS; row += 1) {
    for (let col = 0; col < BOARD_COLS; col += 1) {
      const piece = board[row][col];
      if (piece !== null && piece.owner === player) {
        placements.push({ rank: piece.rank, row, col });
      }
    }
  }

  return placements;
}

/**
 * Rebuilds the authoritative 42-piece board once both players have submitted.
 * Throws VaultStateError when the partial vault cannot form a legal board.
 */
export function completeBoardFromPartial(partial: Board): Board {
  // 1. Delegate the real 21-piece/roster checks to the seeded arbiter.
  try {
    return buildInitialBoard(
      placementsFromBoard(partial, "A"),
      placementsFromBoard(partial, "B"),
    );
  } catch (error) {
    throw new VaultStateError(
      error instanceof Error ? error.message : "The stored setup is incomplete.",
    );
  }
}

/**
 * Writes one player's placements into the vault board, using the same piece id
 * scheme as the arbiter (`A-5G-1`). Throws when a square is already occupied.
 */
export function mergeSetupIntoBoard(
  board: Board,
  player: PlayerId,
  placements: readonly Placement[],
): Board {
  // 1. Work on a copy so the caller's board is never mutated.
  const next = board.map((row) =>
    row.map((cell) => (cell === null ? null : { ...cell }))
  );

  // 2. Number duplicate ranks exactly like buildInitialBoard does.
  const occurrences = new Map<RankCode, number>();

  for (const placement of placements) {
    const occurrence = (occurrences.get(placement.rank) ?? 0) + 1;
    occurrences.set(placement.rank, occurrence);

    const target = next[placement.row][placement.col];
    if (target !== null) {
      throw new VaultStateError(
        `Square (${placement.row},${placement.col}) is already occupied.`,
      );
    }

    next[placement.row][placement.col] = {
      id: `${player}-${placement.rank}-${occurrence}`,
      owner: player,
      rank: placement.rank,
    };
  }

  return next;
}

/** Removes one player's pieces so a retried setup submission is idempotent. */
export function clearPlayerPieces(board: Board, player: PlayerId): Board {
  return board.map((row) =>
    row.map((cell) =>
      cell !== null && cell.owner === player ? null : cell
    )
  );
}

/** Parses a stored position, returning null for anything out of bounds. */
function parsePosition(value: unknown): Position | null {
  if (typeof value !== "object" || value === null) {
    return null;
  }

  const record = value as Record<string, unknown>;
  const row = record.row;
  const col = record.col;

  if (
    typeof row !== "number" || !Number.isInteger(row) ||
    typeof col !== "number" || !Number.isInteger(col)
  ) {
    return null;
  }

  if (row < 0 || row >= BOARD_ROWS || col < 0 || col >= BOARD_COLS) {
    return null;
  }

  return { row, col };
}

/** Parses one player's motion tracker, returning null when it is invalid. */
function parseMotionTracker(value: unknown): MotionTracker | null {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    return null;
  }

  const record = value as Record<string, unknown>;
  const pieceId = record.pieceId;
  const ownMoveCount = record.ownMoveCount;
  const shuttleCount = record.shuttleCount;
  const path = record.path;

  if (pieceId !== null && typeof pieceId !== "string") {
    return null;
  }
  if (typeof ownMoveCount !== "number" || typeof shuttleCount !== "number") {
    return null;
  }
  if (!Array.isArray(path)) {
    return null;
  }

  const parsedPath: Position[] = [];
  for (const entry of path) {
    const position = parsePosition(entry);
    if (position === null) {
      return null;
    }
    parsedPath.push(position);
  }

  const lastFrom = record.lastFrom === null
    ? null
    : parsePosition(record.lastFrom);
  const lastTo = record.lastTo === null ? null : parsePosition(record.lastTo);

  if (record.lastFrom !== null && lastFrom === null) {
    return null;
  }
  if (record.lastTo !== null && lastTo === null) {
    return null;
  }

  return {
    pieceId,
    ownMoveCount,
    shuttleCount,
    lastFrom,
    lastTo,
    path: parsedPath,
  };
}

/**
 * Rebuilds the perpetual tracker from the vault. An empty `{}` (a fresh match)
 * or any malformed value falls back to a clean tracker.
 */
export function trackerFromVault(value: unknown): PerpetualTracker {
  // 1. An empty object is the normal state before the first move.
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    return createEmptyPerpetualTracker();
  }

  const record = value as Record<string, unknown>;
  const players = record.players;
  if (typeof players !== "object" || players === null) {
    return createEmptyPerpetualTracker();
  }

  // 2. Both players must have a valid tracker for the value to be trusted.
  const playerRecord = players as Record<string, unknown>;
  const aTracker = parseMotionTracker(playerRecord.A);
  const bTracker = parseMotionTracker(playerRecord.B);
  if (aTracker === null || bTracker === null) {
    return createEmptyPerpetualTracker();
  }

  return {
    noChallengeHalfMove: record.noChallengeHalfMove === true,
    players: { A: aTracker, B: bTracker },
  };
}

/** Reasons the arbiter itself can produce on a finished match. */
const ARBITER_WIN_REASONS: readonly string[] = [
  "FLAG_CAPTURED",
  "FLAG_BACK_RANK",
  "THIRTY_MOVE_RULE",
  "PERPETUAL_5",
  "PERPETUAL_16",
  "TIMEOUT",
];

/** Narrows a stored `win_reason` to the arbiter's WinReason union. */
function isArbiterWinReason(value: string | null): value is WinReason {
  return value !== null && ARBITER_WIN_REASONS.includes(value);
}

/**
 * Reconstructs the arbiter result for a finished match. RESIGN and AGREEMENT
 * are terminal screen states read straight from `matches`, so they return null
 * here and never re-enter applyMove.
 */
export function resultFromMatch(match: MatchRow): GameResult | null {
  if (match.status !== "FINISHED") {
    return null;
  }
  if (!isArbiterWinReason(match.win_reason)) {
    return null;
  }

  return {
    winner: playerIdForUser(match, match.winner_id),
    reason: match.win_reason,
    isDraw: match.winner_id === null,
  };
}

/**
 * Rebuilds the full arbiter state from the database rows. Used by submit-move
 * and anything that needs the true board with ranks.
 */
export function matchStateFromRows(
  match: MatchRow,
  vault: MatchPrivateRow,
): MatchState {
  return {
    board: boardFromVault(vault.board_state),
    currentTurnPlayer: playerIdForUser(match, match.current_turn_id) ?? "A",
    status: match.status === "FINISHED" ? "FINISHED" : "ACTIVE",
    result: resultFromMatch(match),
    pendingFlagWinPlayer: playerIdForUser(match, vault.pending_flag_win_player),
    completeMovesWithoutChallenge: vault.complete_moves_no_challenge,
    perpetualTracker: trackerFromVault(vault.perpetual_tracker),
    moveCount: match.move_count,
    lastMove: null,
  };
}

/** Builds a fresh ACTIVE state for choose-first-player (nobody has moved). */
export function activeStateFromBoard(
  board: Board,
  firstPlayer: PlayerId,
): MatchState {
  return {
    board,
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

/**
 * Lists the viewer's own pieces that are no longer on the board, in roster
 * order. Piece ids are deterministic (`A-PVT-3`), so no history table is needed.
 */
export function capturedOwn(
  board: Board,
  player: PlayerId,
): CapturedPiece[] {
  // 1. Collect the ids that are still standing for this player.
  const presentIds = new Set<string>();
  for (const row of board) {
    for (const cell of row) {
      if (cell !== null && cell.owner === player) {
        presentIds.add(cell.id);
      }
    }
  }

  // 2. Walk the canonical roster and report every missing occurrence.
  const captured: CapturedPiece[] = [];
  const occurrences = new Map<RankCode, number>();
  for (const rank of ROSTER) {
    const occurrence = (occurrences.get(rank) ?? 0) + 1;
    occurrences.set(rank, occurrence);

    const pieceId = `${player}-${rank}-${occurrence}`;
    if (!presentIds.has(pieceId)) {
      captured.push({ pieceId, rank });
    }
  }

  return captured;
}

/** Counts how many enemy pieces the viewer has eliminated (21 minus alive). */
export function capturedEnemyCount(board: Board, viewer: PlayerId): number {
  const enemy = opponentOf(viewer);
  let enemyAlive = 0;

  for (const row of board) {
    for (const cell of row) {
      if (cell !== null && cell.owner === enemy) {
        enemyAlive += 1;
      }
    }
  }

  return Math.max(0, ROSTER.length - enemyAlive);
}

/** Builds the banner summary for the most recent move (null before move one). */
export function lastMoveSummary(
  match: MatchRow,
  move: MoveRecord | null,
): LastMoveSummary | null {
  if (move === null) {
    return null;
  }

  const movedBy = playerUuid(match, move.player);
  if (movedBy === null) {
    return null;
  }

  return {
    from: { ...move.from },
    to: { ...move.to },
    outcome: move.outcome,
    moved_by: movedBy,
  };
}

/**
 * Builds one player's fog-of-war view. Enemy ranks stay "UNKNOWN" until the
 * match is FINISHED, which is the only place the masking rule is applied.
 */
export function buildPlayerView(
  match: MatchRow,
  viewer: PlayerId,
  board: Board,
  lastMove: MoveRecord | null,
  status: MatchLifecycleStatus,
): PlayerViewPayload {
  const playerId = playerUuid(match, viewer);
  if (playerId === null) {
    throw new VaultStateError("Cannot build a view for a missing player.");
  }

  return {
    match_id: match.id,
    player_id: playerId,
    board_view: sanitizeBoard(board, viewer, status),
    last_move_summary: lastMoveSummary(match, lastMove),
    captured_own: capturedOwn(board, viewer),
    captured_enemy_count: capturedEnemyCount(board, viewer),
  };
}

/**
 * Builds the fully revealed view used when a match ends. A missing or partial
 * board (resign during SETUP/RPS) is safe: dimensions are kept from the
 * existing view instead of throwing CORRUPT_VAULT.
 */
export function buildRevealedView(
  match: MatchRow,
  viewer: PlayerId,
  board: Board | null,
  existing: PlayerViewRow | null,
): PlayerViewPayload {
  const playerId = playerUuid(match, viewer);
  if (playerId === null) {
    throw new VaultStateError("Cannot reveal a view for a missing player.");
  }

  return {
    match_id: match.id,
    player_id: playerId,
    board_view: board === null
      ? (existing?.board_view ?? [])
      : sanitizeBoard(board, viewer, "FINISHED"),
    last_move_summary: existing?.last_move_summary ?? null,
    captured_own: board === null
      ? (existing?.captured_own ?? [])
      : capturedOwn(board, viewer),
    captured_enemy_count: board === null
      ? (existing?.captured_enemy_count ?? 0)
      : capturedEnemyCount(board, viewer),
  };
}

/** Maps an arbiter state back to the vault columns that must persist. */
export function vaultUpdateFor(
  state: MatchState,
  match: MatchRow,
): VaultUpdate {
  return {
    board_state: state.board,
    pending_flag_win_player: state.pendingFlagWinPlayer === null
      ? null
      : playerUuid(match, state.pendingFlagWinPlayer),
    complete_moves_no_challenge: state.completeMovesWithoutChallenge,
    perpetual_tracker: state.perpetualTracker,
  };
}

/**
 * Maps the post-move state to the `matches` columns: next turn, fresh 72-hour
 * deadline, cleared draw offer and (on finish) the winner and win reason.
 */
export function matchUpdateForMove(
  state: MatchState,
  match: MatchRow,
  now: Date,
): MatchUpdate {
  const finished = state.status === "FINISHED" && state.result !== null;
  const winner = finished && state.result !== null ? state.result.winner : null;

  return {
    status: finished ? "FINISHED" : "ACTIVE",
    move_count: state.moveCount,
    current_turn_id: finished
      ? null
      : playerUuid(match, state.currentTurnPlayer),
    turn_deadline: finished ? null : turnDeadlineFrom(now),
    winner_id: winner === null ? null : playerUuid(match, winner),
    win_reason: finished && state.result !== null ? state.result.reason : null,
    draw_offered_by: null,
  };
}
