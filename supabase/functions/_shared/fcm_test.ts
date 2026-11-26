import assert from "node:assert/strict";

import {
  buildFcmMessage,
  buildJwtHeader,
  buildServiceAccountClaims,
  DEFAULT_CHANNEL_ID,
  DEFAULT_TOKEN_URI,
  encodeBase64Url,
  encodeUtf8Base64Url,
  FCM_SCOPE,
  isUnregisteredResponse,
  parseServiceAccount,
} from "./fcm.ts";

const SERVICE_ACCOUNT = {
  project_id: "salpakan-demo",
  client_email: "pusher@salpakan-demo.iam.gserviceaccount.com",
  private_key:
    "-----BEGIN PRIVATE KEY-----\\nMIIEExampleKeyMaterial\\n-----END PRIVATE KEY-----\\n",
  private_key_id: "key-id-1",
  token_uri: "https://oauth2.googleapis.com/token",
};

Deno.test("base64url encoding is URL-safe and unpadded", () => {
  assert.equal(
    encodeBase64Url(new TextEncoder().encode("hello")),
    "aGVsbG8",
  );
  assert.equal(
    encodeUtf8Base64Url("salpakan"),
    "c2FscGFrYW4",
  );
  assert.equal(
    encodeBase64Url(new Uint8Array([251, 255])),
    "-_8",
  );
});

Deno.test("service-account JWT header and claims are well formed", () => {
  assert.deepEqual(buildJwtHeader(), { alg: "RS256", typ: "JWT" });
  assert.deepEqual(buildJwtHeader("key-id-1"), {
    alg: "RS256",
    typ: "JWT",
    kid: "key-id-1",
  });

  const claims = buildServiceAccountClaims(
    { clientEmail: "pusher@example.com" },
    1_700_000_000,
  );
  assert.equal(claims.iss, "pusher@example.com");
  assert.equal(claims.scope, FCM_SCOPE);
  assert.equal(claims.aud, DEFAULT_TOKEN_URI);
  assert.equal(claims.iat, 1_700_000_000);
  assert.equal(claims.exp, 1_700_003_600);
});

Deno.test("FCM message payload includes data and the android channel", () => {
  const message = buildFcmMessage("device-token", {
    title: "Your turn",
    body: "Opponent moved.",
    data: { type: "your_turn", matchId: "match-1" },
  });

  assert.equal(message.message.token, "device-token");
  assert.deepEqual(message.message.notification, {
    title: "Your turn",
    body: "Opponent moved.",
  });
  assert.deepEqual(message.message.data, {
    type: "your_turn",
    matchId: "match-1",
  });
  assert.equal(message.message.android.priority, "high");
  assert.equal(
    message.message.android.notification.channel_id,
    DEFAULT_CHANNEL_ID,
  );

  const custom = buildFcmMessage("device-token", {
    title: "Match",
    body: "Result",
    channelId: "custom_channel",
  });
  assert.equal(
    custom.message.android.notification.channel_id,
    "custom_channel",
  );
  assert.deepEqual(custom.message.data, {});
});

Deno.test("parseServiceAccount accepts JSON, escaped keys and base64", () => {
  const direct = parseServiceAccount(JSON.stringify(SERVICE_ACCOUNT));
  assert.ok(direct);
  assert.equal(direct.projectId, "salpakan-demo");
  assert.equal(direct.privateKeyId, "key-id-1");
  assert.match(direct.privateKey, /\n/);

  const base64 = btoa(JSON.stringify(SERVICE_ACCOUNT));
  const wrapped = parseServiceAccount(base64);
  assert.ok(wrapped);
  assert.equal(wrapped.clientEmail, SERVICE_ACCOUNT.client_email);

  const fallback = parseServiceAccount(
    JSON.stringify({ ...SERVICE_ACCOUNT, project_id: "" }),
    "fallback-project",
  );
  assert.ok(fallback);
  assert.equal(fallback.projectId, "fallback-project");

  assert.equal(
    parseServiceAccount(JSON.stringify({ project_id: "x" })),
    null,
  );
  assert.equal(parseServiceAccount("not-json"), null);
  assert.equal(parseServiceAccount(""), null);
});

Deno.test("unregistered token detection covers FCM error shapes", () => {
  assert.equal(isUnregisteredResponse(404, "{}"), true);
  assert.equal(
    isUnregisteredResponse(400, '{"error":"UNREGISTERED"}'),
    true,
  );
  assert.equal(
    isUnregisteredResponse(400, '{"error":"INVALID_ARGUMENT"}'),
    true,
  );
  assert.equal(isUnregisteredResponse(500, "{}"), false);
});
