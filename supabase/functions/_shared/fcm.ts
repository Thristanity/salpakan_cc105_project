/**
 * Firebase Cloud Messaging (HTTP v1) helper.
 *
 * Reads the service account JSON from FIREBASE_SERVICE_ACCOUNT, signs an OAuth2
 * JWT assertion with Web Crypto, caches the access token, and POSTs messages to
 * the FCM v1 endpoint. Never throws: push delivery must not fail a game action.
 *
 * When FIREBASE_SERVICE_ACCOUNT is not configured, every send is a no-op so the
 * game functions work before Firebase is wired up.
 */

export interface PushNotification {
  readonly title: string;
  readonly body: string;
  readonly channelId?: string;
  readonly data?: Record<string, string>;
}

export interface PushResult {
  readonly sent: boolean;
  readonly skipped: boolean;
  readonly status?: number;
  readonly reason?: string;
  readonly unregistered?: boolean;
}

export interface ServiceAccount {
  readonly projectId: string;
  readonly clientEmail: string;
  readonly privateKey: string;
  readonly privateKeyId?: string;
  readonly tokenUri: string;
}

export interface ServiceAccountClaimsInput {
  readonly clientEmail: string;
  readonly tokenUri?: string;
}

interface AccessTokenCache {
  readonly token: string;
  readonly expiresAt: number;
  readonly accountKey: string;
}

export const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
export const DEFAULT_TOKEN_URI = "https://oauth2.googleapis.com/token";
export const DEFAULT_CHANNEL_ID = "salpakan_matches";
export const SERVICE_ACCOUNT_ENV = "FIREBASE_SERVICE_ACCOUNT";

const TOKEN_ENDPOINT = "https://fcm.googleapis.com/v1/projects";

let cachedToken: AccessTokenCache | null = null;

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function normalizePem(value: string): string {
  return value.replace(/\\n/g, "\n");
}

function decodeBase64(value: string): string {
  const normalized = value
    .replace(/\s+/g, "")
    .replace(/-/g, "+")
    .replace(/_/g, "/");
  const padded = normalized.padEnd(
    Math.ceil(normalized.length / 4) * 4,
    "=",
  );
  return atob(padded);
}

/**
 * Parses a Firebase service-account JSON document. Also accepts a base64
 * wrapper so the secret can be stored without embedded newlines.
 */
export function parseServiceAccount(
  raw: string,
  fallbackProjectId = "",
): ServiceAccount | null {
  if (typeof raw !== "string" || raw.trim().length === 0) {
    return null;
  }

  let jsonText = raw.trim();
  if (!jsonText.startsWith("{")) {
    try {
      jsonText = decodeBase64(jsonText);
    } catch {
      return null;
    }
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(jsonText);
  } catch {
    return null;
  }

  if (!isPlainObject(parsed)) {
    return null;
  }

  const projectId = typeof parsed.project_id === "string" && parsed.project_id
    ? parsed.project_id
    : fallbackProjectId;
  const clientEmail = typeof parsed.client_email === "string"
    ? parsed.client_email
    : "";
  const privateKey = typeof parsed.private_key === "string"
    ? normalizePem(parsed.private_key)
    : "";
  const privateKeyId = typeof parsed.private_key_id === "string"
    ? parsed.private_key_id
    : undefined;
  const tokenUri = typeof parsed.token_uri === "string" && parsed.token_uri
    ? parsed.token_uri
    : DEFAULT_TOKEN_URI;

  if (!projectId || !clientEmail || !privateKey) {
    return null;
  }

  return { projectId, clientEmail, privateKey, privateKeyId, tokenUri };
}

export function encodeBase64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/g, "");
}

export function encodeUtf8Base64Url(value: string): string {
  return encodeBase64Url(new TextEncoder().encode(value));
}

export function buildJwtHeader(keyId?: string): Record<string, string> {
  const header: Record<string, string> = { alg: "RS256", typ: "JWT" };
  if (keyId) {
    header.kid = keyId;
  }
  return header;
}

export function buildServiceAccountClaims(
  account: ServiceAccountClaimsInput,
  nowSeconds: number = Math.floor(Date.now() / 1000),
): Record<string, string | number> {
  return {
    iss: account.clientEmail,
    scope: FCM_SCOPE,
    aud: account.tokenUri || DEFAULT_TOKEN_URI,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  };
}

function pemToDer(pem: string): Uint8Array {
  const base64 = pem
    .replace(/-----BEGIN [^-]+-----/g, "")
    .replace(/-----END [^-]+-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index += 1) {
    bytes[index] = binary.charCodeAt(index);
  }
  return bytes;
}

async function signJwt(
  header: Record<string, string>,
  claims: Record<string, string | number>,
  privateKey: string,
): Promise<string> {
  const encodedHeader = encodeUtf8Base64Url(JSON.stringify(header));
  const encodedClaims = encodeUtf8Base64Url(JSON.stringify(claims));
  const signingInput = `${encodedHeader}.${encodedClaims}`;

  const keyData = pemToDer(privateKey);
  const key = await crypto.subtle.importKey(
    "pkcs8",
    keyData.buffer as ArrayBuffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const payload = new TextEncoder().encode(signingInput);
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    payload.buffer as ArrayBuffer,
  );

  return `${signingInput}.${encodeBase64Url(new Uint8Array(signature))}`;
}

function loadServiceAccount(): ServiceAccount | null {
  const raw = Deno.env.get(SERVICE_ACCOUNT_ENV);
  if (!raw) {
    return null;
  }
  return parseServiceAccount(
    raw,
    Deno.env.get("FIREBASE_PROJECT_ID") ?? "",
  );
}

async function getAccessToken(account: ServiceAccount): Promise<string> {
  const accountKey = `${account.clientEmail}:${account.projectId}`;
  const now = Date.now();
  if (
    cachedToken !== null &&
    cachedToken.accountKey === accountKey &&
    cachedToken.expiresAt > now
  ) {
    return cachedToken.token;
  }

  const issuedAt = Math.floor(now / 1000);
  const assertion = await signJwt(
    buildJwtHeader(account.privateKeyId),
    buildServiceAccountClaims(account, issuedAt),
    account.privateKey,
  );

  const body = new URLSearchParams({
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
    assertion,
  });

  const response = await fetch(account.tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
  });

  if (!response.ok) {
    const text = await response.text().catch(() => "");
    throw new Error(
      `FCM token exchange failed (${response.status}): ${
        text.slice(0, 300)
      }`,
    );
  }

  const payload = await response.json() as {
    access_token?: string;
    expires_in?: number;
  };
  if (!payload.access_token) {
    throw new Error("FCM token exchange returned no access_token.");
  }

  const ttlSeconds = Math.max(60, payload.expires_in ?? 3600);
  cachedToken = {
    token: payload.access_token,
    expiresAt: now + ttlSeconds * 1000 - 60_000,
    accountKey,
  };
  return payload.access_token;
}

export interface FcmMessage {
  readonly message: {
    readonly token: string;
    readonly notification: { readonly title: string; readonly body: string };
    readonly data: Record<string, string>;
    readonly android: {
      readonly priority: "high";
      readonly notification: {
        readonly channel_id: string;
        readonly sound: "default";
      };
    };
  };
}

export function buildFcmMessage(
  token: string,
  notification: PushNotification,
): FcmMessage {
  return {
    message: {
      token,
      notification: {
        title: notification.title,
        body: notification.body,
      },
      data: { ...(notification.data ?? {}) },
      android: {
        priority: "high",
        notification: {
          channel_id: notification.channelId ?? DEFAULT_CHANNEL_ID,
          sound: "default",
        },
      },
    },
  };
}

export function isUnregisteredResponse(
  status: number,
  bodyText: string,
): boolean {
  if (status === 404) {
    return true;
  }
  const upper = bodyText.toUpperCase();
  return upper.includes("UNREGISTERED") ||
    upper.includes("REGISTRATION TOKEN IS NOT REGISTERED") ||
    upper.includes("INVALID_ARGUMENT");
}

async function postFcmMessage(
  account: ServiceAccount,
  token: string,
  notification: PushNotification,
): Promise<Response> {
  const accessToken = await getAccessToken(account);
  return await fetch(
    `${TOKEN_ENDPOINT}/${account.projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${accessToken}`,
      },
      body: JSON.stringify(buildFcmMessage(token, notification)),
    },
  );
}

/**
 * Sends one notification to one device token. Returns a result instead of
 * throwing; delivery failures are logged and never break the caller.
 */
export async function sendFcmNotification(
  token: string,
  notification: PushNotification,
): Promise<PushResult> {
  if (!token) {
    return { sent: false, skipped: true, reason: "missing_token" };
  }

  let account: ServiceAccount | null;
  try {
    account = loadServiceAccount();
  } catch (error) {
    console.error(
      `[fcm] could not read ${SERVICE_ACCOUNT_ENV}: ${
        error instanceof Error ? error.message : String(error)
      }`,
    );
    return { sent: false, skipped: true, reason: "invalid_configuration" };
  }

  if (account === null) {
    return { sent: false, skipped: true, reason: "not_configured" };
  }

  let response: Response;
  try {
    response = await postFcmMessage(account, token, notification);
    if (response.status === 401) {
      cachedToken = null;
      response = await postFcmMessage(account, token, notification);
    }
  } catch (error) {
    console.error(
      `[fcm] send failed: ${error instanceof Error ? error.message : String(error)}`,
    );
    return { sent: false, skipped: false, reason: "network_error" };
  }

  const bodyText = await response.text().catch(() => "");
  if (response.ok) {
    return { sent: true, skipped: false, status: response.status };
  }

  const unregistered = isUnregisteredResponse(response.status, bodyText);
  console.warn(
    `[fcm] delivery failed (${response.status})${
      unregistered ? " [unregistered token]" : ""
    }`,
  );

  return {
    sent: false,
    skipped: false,
    status: response.status,
    reason: unregistered ? "unregistered_token" : "fcm_error",
    unregistered,
  };
}

