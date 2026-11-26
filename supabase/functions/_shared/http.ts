/**
 * SHARED: HTTP helpers
 * CORS, JSON envelopes, request parsing and typed API errors.
 * Imported by every Edge Function in supabase/functions/<function-name>/index.ts.
 */

/** Headers that allow the Flutter Web build to call the functions. */
export const CORS_HEADERS: Readonly<Record<string, string>> = Object.freeze({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
});

/** Shape returned to the client for any failed request. */
export interface ApiErrorPayload {
  readonly error: {
    readonly code: string;
    readonly message: string;
    readonly details?: unknown;
  };
}

/**
 * Error type that carries the HTTP status and a stable machine-readable code.
 * Handlers throw it; `errorResponse` turns it into the JSON envelope.
 */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly details?: unknown;

  constructor(status: number, code: string, message: string, details?: unknown) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

/** Builds a 400 error for malformed or missing fields. */
export function badRequest(
  code: string,
  message: string,
  details?: unknown,
): ApiError {
  return new ApiError(400, code, message, details);
}

/** Builds a 401 error for a missing or expired bearer token. */
export function unauthorized(code: string, message: string): ApiError {
  return new ApiError(401, code, message);
}

/** Builds a 403 error when the caller is not allowed to act on this match. */
export function forbidden(code: string, message: string): ApiError {
  return new ApiError(403, code, message);
}

/** Builds a 404 error for unknown profiles, matches or room codes. */
export function notFound(code: string, message: string): ApiError {
  return new ApiError(404, code, message);
}

/** Builds a 409 error for races, caps and already-submitted actions. */
export function conflict(code: string, message: string): ApiError {
  return new ApiError(409, code, message);
}

/** Builds a 422 error when the payload is well formed but rules reject it. */
export function unprocessable(
  code: string,
  message: string,
  details?: unknown,
): ApiError {
  return new ApiError(422, code, message, details);
}

/**
 * Answers the browser CORS preflight with 204, or returns null for real calls.
 * Every handler calls this before anything else.
 */
export function preflight(req: Request): Response | null {
  // 1. Only OPTIONS requests are preflights; everything else continues.
  if (req.method !== "OPTIONS") {
    return null;
  }

  // 2. A body-less 204 tells the browser the real request may proceed.
  return new Response(null, { status: 204, headers: CORS_HEADERS });
}

/** Serialises a success payload with CORS and JSON headers. */
export function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

/**
 * Serialises any thrown value into `{ error: { code, message, details } }`.
 * Unknown failures are logged and reported as a generic 500.
 */
export function errorResponse(error: unknown): Response {
  // 1. Known API errors keep their status and code for the Flutter client.
  if (error instanceof ApiError) {
    const payload: ApiErrorPayload = {
      error: error.details === undefined
        ? { code: error.code, message: error.message }
        : { code: error.code, message: error.message, details: error.details },
    };
    return jsonResponse(payload, error.status);
  }

  // 2. Anything else is a bug: log the stack, hide internals from the client.
  console.error(
    `[http] unexpected error: ${
      error instanceof Error ? error.stack ?? error.message : String(error)
    }`,
  );
  return jsonResponse(
    {
      error: {
        code: "INTERNAL_ERROR",
        message: "Something went wrong on the server.",
      },
    },
    500,
  );
}

/** Reads a JSON object body, rejecting arrays, primitives and bad JSON. */
export async function readJsonBody(
  req: Request,
): Promise<Record<string, unknown>> {
  // 1. Parsing failures are always the caller's fault (400).
  let raw: unknown;
  try {
    raw = await req.json();
  } catch {
    throw badRequest("INVALID_BODY", "Request body must be valid JSON.");
  }

  // 2. Only an object body is meaningful for these commands.
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) {
    throw badRequest("INVALID_BODY", "Request body must be a JSON object.");
  }

  return raw as Record<string, unknown>;
}

/** Requires a trimmed, non-empty string no longer than `maxLength`. */
export function requireString(
  value: unknown,
  field: string,
  maxLength = 200,
): string {
  // 1. Missing or non-string values are malformed requests.
  if (typeof value !== "string" || value.trim().length === 0) {
    throw badRequest("INVALID_BODY", `${field} must be a non-empty string.`);
  }

  // 2. Trim before measuring so spaces do not sneak past the limit.
  const trimmed = value.trim();
  if (trimmed.length > maxLength) {
    throw badRequest(
      "INVALID_BODY",
      `${field} must be at most ${maxLength} characters.`,
    );
  }

  return trimmed;
}

/** Accepts an optional string, returning null when it is absent or empty. */
export function optionalString(
  value: unknown,
  field: string,
  maxLength: number,
): string | null {
  // 1. Absent values are fine and mean "use the default".
  if (value === undefined || value === null) {
    return null;
  }

  // 2. Present values must still be strings.
  if (typeof value !== "string") {
    throw badRequest("INVALID_BODY", `${field} must be a string.`);
  }

  // 3. Blank strings collapse to null so defaults apply.
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return null;
  }

  // 4. Length violations are a validation error (422), not a syntax error.
  if (trimmed.length > maxLength) {
    throw unprocessable(
      "FIELD_TOO_LONG",
      `${field} must be at most ${maxLength} characters.`,
    );
  }

  return trimmed;
}

/** Matches the canonical 8-4-4-4-12 UUID text form. */
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Requires a UUID string, rejecting anything that could confuse Postgres. */
export function requireUuid(value: unknown, field: string): string {
  // 1. Non-strings and non-UUID shapes are rejected before touching the DB.
  if (typeof value !== "string" || !UUID_PATTERN.test(value)) {
    throw badRequest("INVALID_BODY", `${field} must be a UUID.`);
  }

  return value;
}
