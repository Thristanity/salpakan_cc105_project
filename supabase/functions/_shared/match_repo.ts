/**
 * SHARED: Match repository
 * Every Postgres read/write for the seven Edge Functions lives here.
 * Impure module (Supabase + FCM) used only by the seven Edge Function handlers.
 */

import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

import type { PlayerId } from "./arbiter.ts";
import { sendFcmNotification, type PushNotification } from "./fcm.ts";
import { ApiError, conflict, forbidden, notFound } from "./http.ts";
import {
  type MatchPrivateRow,
  type MatchRow,
  OPEN_MATCH_STATUSES,
  type PlayerViewPayload,
  type PlayerViewRow,
  playerIdForUser,
  type VaultUpdate,
} from "./match_state.ts";

/** Hard cap from the PRD: five unfinished matches per player. */
export const MAX_OPEN_MATCHES = 5;

/** The profile fields the functions need (never `fcm_token` in responses). */
export interface ProfileRow {
  readonly id: string;
  readonly username: string;
  readonly wins: number;
  readonly losses: number;
  readonly draws: number;
}

/** Values required to insert a brand new open match. */
export interface NewMatchValues {
  readonly player_a: string;
  readonly match_type: "ROOM" | "PUBLIC";
  readonly room_code: string | null;
  readonly room_name: string;
  readonly status: "WAITING_FOR_OPPONENT";
}

/** Values required to append one row to the fog-of-war safe move log. */
export interface NewMoveValues {
  readonly match_id: string;
  readonly move_number: number;
  readonly player_id: string;
  readonly from_pos: { readonly row: number; readonly col: number };
  readonly to_pos: { readonly row: number; readonly col: number };
  readonly outcome: string;
}

/** One notification destined for one profile. */
export interface NotificationTarget {
  readonly userId: string;
  readonly notification: PushNotification;
}

/** Loads the caller's profile, which every function needs for usernames. */
export async function loadProfile(
  client: SupabaseClient,
  userId: string,
): Promise<ProfileRow> {
  const { data, error } = await client
    .from("profiles")
    .select("id, username, wins, losses, draws")
    .eq("id", userId)
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "PROFILE_LOOKUP_FAILED", error.message);
  }
  if (!data) {
    throw notFound("PROFILE_NOT_FOUND", "Your player profile is missing.");
  }

  return data as ProfileRow;
}

/** Counts the matches that still occupy one of the player's five slots. */
export async function countOpenMatches(
  client: SupabaseClient,
  userId: string,
): Promise<number> {
  const { count, error } = await client
    .from("matches")
    .select("id", { count: "exact", head: true })
    .or(`player_a.eq.${userId},player_b.eq.${userId}`)
    .in("status", OPEN_MATCH_STATUSES);

  if (error) {
    throw new ApiError(500, "MATCH_COUNT_FAILED", error.message);
  }

  return count ?? 0;
}

/** Throws the PRD's 5-match-cap error when the player is already full. */
export async function ensureMatchCapacity(
  client: SupabaseClient,
  userId: string,
): Promise<void> {
  const openMatches = await countOpenMatches(client, userId);
  if (openMatches >= MAX_OPEN_MATCHES) {
    throw conflict(
      "MATCH_LIMIT_REACHED",
      `You already have ${MAX_OPEN_MATCHES} open matches. Finish or cancel one first.`,
    );
  }
}

/** Loads any match by id (404 when it no longer exists). */
export async function loadMatch(
  client: SupabaseClient,
  matchId: string,
): Promise<MatchRow> {
  const { data, error } = await client
    .from("matches")
    .select("*")
    .eq("id", matchId)
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "MATCH_LOOKUP_FAILED", error.message);
  }
  if (!data) {
    throw notFound("MATCH_NOT_FOUND", "That match no longer exists.");
  }

  return data as MatchRow;
}

/** Loads the locked vault row that belongs to a match. */
export async function loadVault(
  client: SupabaseClient,
  matchId: string,
): Promise<MatchPrivateRow> {
  const { data, error } = await client
    .from("matches_private")
    .select("*")
    .eq("match_id", matchId)
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "VAULT_LOOKUP_FAILED", error.message);
  }
  if (!data) {
    throw new ApiError(500, "VAULT_MISSING", "The match vault is missing.");
  }

  return data as MatchPrivateRow;
}

/** Loads one player's fog-of-war view, or null before choose-first-player. */
export async function loadView(
  client: SupabaseClient,
  matchId: string,
  playerId: string,
): Promise<PlayerViewRow | null> {
  const { data, error } = await client
    .from("player_views")
    .select("*")
    .eq("match_id", matchId)
    .eq("player_id", playerId)
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "VIEW_LOOKUP_FAILED", error.message);
  }

  return (data as PlayerViewRow | null) ?? null;
}

/** Loads a match and proves the caller is one of its two players. */
export async function loadMatchForUser(
  client: SupabaseClient,
  matchId: string,
  userId: string,
): Promise<{ match: MatchRow; player: PlayerId }> {
  const match = await loadMatch(client, matchId);
  const player = playerIdForUser(match, userId);

  if (player === null) {
    throw forbidden("FORBIDDEN", "You are not a player in this match.");
  }

  return { match, player };
}

/** Finds the open private room that owns a six-character code. */
export async function findOpenMatchByRoomCode(
  client: SupabaseClient,
  roomCode: string,
): Promise<MatchRow> {
  const { data, error } = await client
    .from("matches")
    .select("*")
    .eq("room_code", roomCode)
    .eq("status", "WAITING_FOR_OPPONENT")
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "ROOM_LOOKUP_FAILED", error.message);
  }
  if (!data) {
    throw notFound("MATCH_NOT_FOUND", "No open room uses that code.");
  }

  return data as MatchRow;
}

/** Finds an open public challenge by match id. */
export async function findOpenPublicMatch(
  client: SupabaseClient,
  matchId: string,
): Promise<MatchRow> {
  const { data, error } = await client
    .from("matches")
    .select("*")
    .eq("id", matchId)
    .eq("match_type", "PUBLIC")
    .eq("status", "WAITING_FOR_OPPONENT")
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "CHALLENGE_LOOKUP_FAILED", error.message);
  }
  if (!data) {
    throw notFound("MATCH_NOT_FOUND", "That public challenge is closed.");
  }

  return data as MatchRow;
}

/** Inserts one open match and returns the stored row. */
export async function insertMatch(
  client: SupabaseClient,
  values: NewMatchValues,
): Promise<MatchRow> {
  const { data, error } = await client
    .from("matches")
    .insert(values)
    .select("*")
    .single();

  if (error) {
    // 23505 = duplicate room_code: the caller retries with a fresh code.
    if (error.code === "23505") {
      throw conflict(
        "ROOM_CODE_TAKEN",
        "That room code is already in use. Try again.",
      );
    }
    throw new ApiError(500, "MATCH_INSERT_FAILED", error.message);
  }

  return data as MatchRow;
}

/** Creates the locked vault row that every match owns from birth. */
export async function insertVault(
  client: SupabaseClient,
  matchId: string,
): Promise<void> {
  const { error } = await client
    .from("matches_private")
    .insert({ match_id: matchId });

  if (error) {
    throw new ApiError(500, "VAULT_INSERT_FAILED", error.message);
  }
}

/** Deletes a match (used to roll back a failed create-match). */
export async function deleteMatch(
  client: SupabaseClient,
  matchId: string,
): Promise<void> {
  const { error } = await client.from("matches").delete().eq("id", matchId);
  if (error) {
    throw new ApiError(500, "MATCH_DELETE_FAILED", error.message);
  }
}

/**
 * Updates a match only while every expected column still has its old value.
 * Returns null when another writer got there first (optimistic concurrency).
 */
export async function updateMatchExpecting(
  client: SupabaseClient,
  matchId: string,
  patch: object,
  expected: Record<string, unknown>,
): Promise<MatchRow | null> {
  // 1. Start with the row id and add one equality guard per expected column.
  let query = client.from("matches").update(patch).eq("id", matchId);
  for (const [column, value] of Object.entries(expected)) {
    query = value === null ? query.is(column, null) : query.eq(column, value);
  }

  // 2. Returning the row tells the caller whether the guard matched.
  const { data, error } = await query.select("*").maybeSingle();

  if (error) {
    throw new ApiError(500, "MATCH_UPDATE_FAILED", error.message);
  }

  return (data as MatchRow | null) ?? null;
}

/** Updates a match unconditionally and returns the stored row. */
export async function updateMatch(
  client: SupabaseClient,
  matchId: string,
  patch: Record<string, unknown>,
): Promise<MatchRow> {
  const { data, error } = await client
    .from("matches")
    .update(patch)
    .eq("id", matchId)
    .select("*")
    .single();

  if (error) {
    throw new ApiError(500, "MATCH_UPDATE_FAILED", error.message);
  }

  return data as MatchRow;
}

/**
 * Persists vault columns only while `updated_at` still matches the value that
 * was read. A 0-row update means the opponent submitted at the same moment.
 */
export async function saveVault(
  client: SupabaseClient,
  matchId: string,
  update: VaultUpdate,
  expectedUpdatedAt: string,
): Promise<void> {
  const { data, error } = await client
    .from("matches_private")
    .update(update)
    .eq("match_id", matchId)
    .eq("updated_at", expectedUpdatedAt)
    .select("match_id")
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "VAULT_UPDATE_FAILED", error.message);
  }
  if (!data) {
    throw conflict(
      "CONCURRENT_UPDATE",
      "The match state changed while you were submitting. Reload and try again.",
    );
  }
}

/** Appends one generic move row (never stores piece ranks). */
export async function insertMove(
  client: SupabaseClient,
  values: NewMoveValues,
): Promise<void> {
  const { error } = await client.from("moves").insert(values);
  if (error) {
    throw new ApiError(500, "MOVE_LOG_FAILED", error.message);
  }
}

/** Inserts or replaces both players' fog-of-war views. */
export async function upsertViews(
  client: SupabaseClient,
  views: readonly PlayerViewPayload[],
): Promise<void> {
  const { error } = await client
    .from("player_views")
    .upsert([...views], { onConflict: "match_id,player_id" });

  if (error) {
    throw new ApiError(500, "VIEW_UPDATE_FAILED", error.message);
  }
}

/** Increments wins/losses/draws atomically through the SQL helper. */
export async function applyMatchStats(
  client: SupabaseClient,
  playerA: string,
  playerB: string,
  winnerId: string | null,
): Promise<void> {
  const { error } = await client.rpc("record_match_stats", {
    p_player_a: playerA,
    p_player_b: playerB,
    p_winner: winnerId,
  });

  if (error) {
    throw new ApiError(500, "STATS_UPDATE_FAILED", error.message);
  }
}

/** Reads a profile's device token (service role only; clients cannot). */
export async function loadFcmToken(
  client: SupabaseClient,
  userId: string,
): Promise<string | null> {
  const { data, error } = await client
    .from("profiles")
    .select("fcm_token")
    .eq("id", userId)
    .maybeSingle();

  if (error) {
    throw new ApiError(500, "TOKEN_LOOKUP_FAILED", error.message);
  }

  const row = data as { fcm_token: string | null } | null;
  return row?.fcm_token ?? null;
}

/**
 * Sends one push notification. Failures are logged and swallowed so a delivery
 * problem never fails the game action; dead tokens are cleared from the profile.
 */
export async function notifyUser(
  client: SupabaseClient,
  userId: string,
  notification: PushNotification,
): Promise<void> {
  try {
    // 1. No token means the player has not enabled push on this device.
    const token = await loadFcmToken(client, userId);
    if (!token) {
      return;
    }

    // 2. Ask FCM for delivery; the helper never throws.
    const result = await sendFcmNotification(token, notification);

    // 3. FCM told us the token is dead, so remove it to stop future attempts.
    if (result.unregistered) {
      await client.from("profiles").update({ fcm_token: null }).eq("id", userId);
    }
  } catch (error) {
    console.error(
      `[notify] could not push to ${userId}: ${
        error instanceof Error ? error.message : String(error)
      }`,
    );
  }
}

/** Delivers a batch of notifications sequentially, one failure at a time. */
export async function notifyUsers(
  client: SupabaseClient,
  targets: readonly NotificationTarget[],
): Promise<void> {
  for (const target of targets) {
    await notifyUser(client, target.userId, target.notification);
  }
}
