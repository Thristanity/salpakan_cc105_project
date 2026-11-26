/**
 * SHARED: Supabase service client
 * Creates the service-role client and authenticates the calling player's JWT.
 * Used by all seven Edge Functions; only this module reads Supabase secrets.
 */

import {
  createClient,
  type SupabaseClient,
  type User,
} from "npm:@supabase/supabase-js@2";

import { ApiError, unauthorized } from "./http.ts";

/** Alias kept short because every repository function takes one. */
export type ServiceClient = SupabaseClient;

/**
 * Builds a service-role client. The key is injected by the Edge Runtime, so it
 * is never committed and never shipped to Flutter.
 */
export function createServiceClient(): ServiceClient {
  // 1. Read the credentials the Supabase Edge Runtime injects at boot.
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  // 2. Fail loudly during deployment if the project is misconfigured.
  if (!supabaseUrl || !serviceRoleKey) {
    throw new ApiError(
      500,
      "MISSING_ENV",
      "Supabase service credentials are not configured.",
    );
  }

  // 3. Server-side clients never persist or refresh sessions.
  return createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });
}

/**
 * Validates the caller's `Authorization: Bearer <jwt>` header and returns the
 * Supabase user. Throws a 401 ApiError when the token is missing or invalid.
 */
export async function requireUser(
  client: ServiceClient,
  req: Request,
): Promise<User> {
  // 1. Split "Bearer <token>" without trusting the header's casing.
  const authorization = req.headers.get("Authorization") ?? "";
  const hasBearerPrefix = authorization.toLowerCase().startsWith("bearer ");
  const token = hasBearerPrefix ? authorization.slice(7).trim() : "";

  if (token.length === 0) {
    throw unauthorized("UNAUTHORIZED", "Sign in again to continue.");
  }

  // 2. Ask Supabase Auth who this token belongs to.
  const { data, error } = await client.auth.getUser(token);
  if (error || !data.user) {
    throw unauthorized(
      "UNAUTHORIZED",
      "Your session expired. Sign in again.",
    );
  }

  return data.user;
}
