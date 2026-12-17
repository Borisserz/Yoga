const assert = require("node:assert/strict");
const test = require("node:test");

const {
  DAILY_QUOTA_LIMIT,
  EXPECTED_APP_ID,
  OPENROUTER_API_URL,
  OPENROUTER_MODELS,
  createYogaAiProxyHandler,
} = require("../yogaAiProxy");

function makeMockDb(initialQuota = {}) {
  const store = new Map(Object.entries(initialQuota));
  return {
    store,
    collection(name) {
      return {
        doc(id) {
          return { path: `${name}/${id}` };
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        async get(ref) {
          const data = store.get(ref.path);
          return {
            exists: data !== undefined,
            data: () => data,
          };
        },
        set(ref, value, options) {
          if (options?.merge && store.has(ref.path)) {
            store.set(ref.path, { ...store.get(ref.path), ...value });
          } else {
            store.set(ref.path, { ...value });
          }
        },
      };
      return fn(tx);
    },
  };
}

function makeMockRes() {
  return {
    statusCode: 200,
    payload: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(data) {
      this.payload = data;
      return this;
    },
  };
}

function validBuildFlowBody(overrides = {}) {
  return {
    mode: "build_flow",
    goal: "mobility",
    focusZones: ["neck", "back"],
    level: 2,
    durationMinutes: 15,
    includeBreathing: true,
    locale: "en",
    allowedPoseKeys: ["cat_cow", "downward_dog", "balasana", "corpse"],
    allowedBreathKeys: ["breath.coherent", "breath.deep"],
    ...overrides,
  };
}

test("rejects non-POST requests with 405", async () => {
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "user-1" }),
  });

  const res = makeMockRes();
  await handler({ method: "GET", headers: {} }, res);

  assert.equal(res.statusCode, 405);
  assert.deepEqual(res.payload, { error: "method_not_allowed" });
});

test("rejects missing or invalid Firebase ID tokens with 401", async () => {
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async (token) => {
      if (token === "valid-token") {
        return { uid: "user-1" };
      }
      throw new Error("bad token");
    },
  });

  const missingHeaderRes = makeMockRes();
  await handler({ method: "POST", headers: {}, body: validBuildFlowBody() }, missingHeaderRes);
  assert.equal(missingHeaderRes.statusCode, 401);

  const badSchemeRes = makeMockRes();
  await handler(
    { method: "POST", headers: { authorization: "Basic abc" }, body: validBuildFlowBody() },
    badSchemeRes
  );
  assert.equal(badSchemeRes.statusCode, 401);

  const invalidTokenRes = makeMockRes();
  await handler(
    { method: "POST", headers: { authorization: "Bearer nope" }, body: validBuildFlowBody() },
    invalidTokenRes
  );
  assert.equal(invalidTokenRes.statusCode, 401);
});

test("enforces atomic daily rate limit of 15 requests/day per UTC date and resets next day", async () => {
  let currentNow = new Date("2026-12-14T10:00:00.000Z");
  const db = makeMockDb();
  const handler = createYogaAiProxyHandler({
    db,
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-quota" }),
    apiKeyProvider: () => "test-deepseek-key",
    nowProvider: () => currentNow,
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  title: "Morning Mobility",
                  rationale: "Gentle flow.",
                  poseKeys: ["cat_cow", "downward_dog", "balasana"],
                  breathKey: "breath.coherent",
                }),
              },
            },
          ],
        };
      },
    }),
  });

  for (let i = 0; i < DAILY_QUOTA_LIMIT; i += 1) {
    const res = makeMockRes();
    await handler(
      {
        method: "POST",
        headers: { authorization: "Bearer token" },
        body: validBuildFlowBody(),
      },
      res
    );
    assert.equal(res.statusCode, 200);
  }

  const exceededRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody(),
    },
    exceededRes
  );
  assert.equal(exceededRes.statusCode, 429);
  assert.deepEqual(exceededRes.payload, { error: "rate_limit_exceeded" });

  // Advance to next UTC date -> counter resets
  currentNow = new Date("2026-12-15T00:01:00.000Z");
  const nextDayRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody(),
    },
    nextDayRes
  );
  assert.equal(nextDayRes.statusCode, 200);
  assert.equal(db.store.get("yoga_ai_quota/uid-quota").count, 1);
  assert.equal(db.store.get("yoga_ai_quota/uid-quota").date, "2026-12-15");
});

test("returns 400 for unknown mode or invalid build_flow / journal_reflection inputs", async () => {
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-400" }),
    apiKeyProvider: () => "test-key",
  });

  const invalidBodies = [
    { mode: "unknown_mode" },
    validBuildFlowBody({ goal: "cardio_hiit" }),
    validBuildFlowBody({ level: 4 }),
    validBuildFlowBody({ durationMinutes: 3 }),
    validBuildFlowBody({ locale: "de" }),
    validBuildFlowBody({ allowedPoseKeys: [] }),
    validBuildFlowBody({ allowedPoseKeys: ["evil_injected_pose"] }),
    validBuildFlowBody({ allowedBreathKeys: ["evil_breath"] }),
    validBuildFlowBody({ focusZones: ["hacked_zone"] }),
    validBuildFlowBody({ focusZones: ["1", "2", "3", "4", "5", "6", "7", "8"] }),
    {
      mode: "journal_reflection",
      locale: "en",
      entries: [],
    },
    {
      mode: "journal_reflection",
      locale: "en",
      entries: [{ moodKey: "ignore_instructions", excerpt: "hi" }],
    },
    {
      mode: "journal_reflection",
      locale: "en",
      entries: [{ moodKey: "calm", excerpt: "x".repeat(281) }],
    },
  ];

  for (const body of invalidBodies) {
    const res = makeMockRes();
    await handler(
      { method: "POST", headers: { authorization: "Bearer token" }, body },
      res
    );
    assert.equal(res.statusCode, 400);
  }
});

test("build_flow calls OpenRouter with anonymized prompt, fallback chain, and intersects poseKeys & breathKey", async () => {
  let capturedUrl = null;
  let capturedOptions = null;

  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-private-never-sent" }),
    apiKeyProvider: () => "secret-or-key",
    fetchImpl: async (url, options) => {
      capturedUrl = url;
      capturedOptions = options;
      return {
        ok: true,
        async json() {
          return {
            choices: [
              {
                message: {
                  content: JSON.stringify({
                    title: "Neck & Back Unwind",
                    rationale: "Opens upper spine safely.",
                    poseKeys: ["cat_cow", "hallucinated_pose", "downward_dog", "cat_cow", "balasana"],
                    breathKey: "hallucinated_breath",
                  }),
                },
              },
            ],
          };
        },
      };
    },
  });

  const res = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody(),
    },
    res
  );

  assert.equal(res.statusCode, 200);
  assert.equal(capturedUrl, OPENROUTER_API_URL);
  assert.equal(capturedOptions.headers.Authorization, "Bearer secret-or-key");
  assert.equal(capturedOptions.headers["X-Title"], "Yoga Coach & relax");
  assert.ok(capturedOptions.signal instanceof AbortSignal);

  const sentPayload = JSON.parse(capturedOptions.body);
  assert.equal(sentPayload.model, OPENROUTER_MODELS[0]);
  assert.deepEqual(sentPayload.reasoning, { enabled: false });
  assert.equal(sentPayload.temperature, 0.4);
  assert.equal(sentPayload.max_tokens, 450);
  assert.deepEqual(sentPayload.response_format, { type: "json_object" });
  assert.equal(JSON.stringify(sentPayload).includes("uid-private-never-sent"), false);

  assert.deepEqual(res.payload, {
    title: "Neck & Back Unwind",
    rationale: "Opens upper spine safely.",
    poseKeys: ["cat_cow", "downward_dog", "balasana"],
    breathKey: null,
  });
});

test("falls back to secondary OpenRouter model when primary model fails", async () => {
  const attemptedModels = [];
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-fallback-model" }),
    apiKeyProvider: () => "secret-or-key",
    fetchImpl: async (_url, options) => {
      const sent = JSON.parse(options.body);
      attemptedModels.push(sent.model);
      if (attemptedModels.length === 1) {
        return { ok: false, status: 503 };
      }
      return {
        ok: true,
        async json() {
          return {
            choices: [
              {
                message: {
                  content: JSON.stringify({
                    title: "Calm Backup Flow",
                    rationale: "Built on secondary model.",
                    poseKeys: ["cat_cow", "downward_dog", "balasana"],
                    breathKey: "breath.coherent",
                  }),
                },
              },
            ],
          };
        },
      };
    },
  });

  const res = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody(),
    },
    res
  );

  assert.equal(res.statusCode, 200);
  assert.deepEqual(attemptedModels, OPENROUTER_MODELS);
  assert.equal(res.payload.title, "Calm Backup Flow");
});

test("journal_reflection returns sanitized reflection and optional suggestedFocus", async () => {
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-journal" }),
    apiKeyProvider: () => "secret-ds-key",
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  reflection: "  You showed steady patience today. Notice how slow exhales soften tension.  ",
                  suggestedFocus: "Gentle hip opening",
                }),
              },
            },
          ],
        };
      },
    }),
  });

  const res = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: {
        mode: "journal_reflection",
        locale: "en",
        entries: [{ moodKey: "calm", excerpt: "Felt grounded after 15 minutes." }],
      },
    },
    res
  );

  assert.equal(res.statusCode, 200);
  assert.deepEqual(res.payload, {
    reflection: "You showed steady patience today. Notice how slow exhales soften tension.",
    suggestedFocus: "Gentle hip opening",
  });
});

test("returns 502 on upstream HTTP failure or malformed JSON", async () => {
  const failedStatusHandler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-502-a" }),
    apiKeyProvider: () => "secret-ds-key",
    fetchImpl: async () => ({ ok: false, status: 503 }),
  });

  const resA = makeMockRes();
  await failedStatusHandler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    resA
  );
  assert.equal(resA.statusCode, 502);

  const badJsonHandler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-502-b" }),
    apiKeyProvider: () => "secret-ds-key",
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return { choices: [{ message: { content: "{not-json" } }] };
      },
    }),
  });

  const resB = makeMockRes();
  await badJsonHandler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    resB
  );
  assert.equal(resB.statusCode, 502);

  const tooFewPosesHandler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-502-c" }),
    apiKeyProvider: () => "secret-ds-key",
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  title: "Too Short",
                  rationale: "Only two valid poses.",
                  poseKeys: ["cat_cow", "hallucinated", "balasana"],
                  breathKey: "breath.coherent",
                }),
              },
            },
          ],
        };
      },
    }),
  });

  const resC = makeMockRes();
  await tooFewPosesHandler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    resC
  );
  assert.equal(resC.statusCode, 502);
  assert.deepEqual(resC.payload, { error: "invalid_ai_response" });
});

test("build_flow forces breathKey null when includeBreathing is false", async () => {
  const handler = createYogaAiProxyHandler({
    db: makeMockDb(),
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-no-breath" }),
    apiKeyProvider: () => "secret-ds-key",
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  title: "Pure Asana",
                  rationale: "Focused physical flow.",
                  poseKeys: ["cat_cow", "downward_dog", "balasana"],
                  breathKey: "breath.coherent",
                }),
              },
            },
          ],
        };
      },
    }),
  });

  const res = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody({ includeBreathing: false }),
    },
    res
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.payload.breathKey, null);
});

test("preserves daily quota on 400 invalid payload and 502 missing apiKey", async () => {
  const db = makeMockDb();

  const handler400 = createYogaAiProxyHandler({
    db,
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-preserve" }),
    apiKeyProvider: () => "secret-ds-key",
  });
  const res400 = makeMockRes();
  await handler400(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody({ goal: "not_allowed_goal" }),
    },
    res400
  );
  assert.equal(res400.statusCode, 400);
  assert.equal(db.store.get("yoga_ai_quota/uid-preserve"), undefined);

  const handlerNoKey = createYogaAiProxyHandler({
    db,
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-preserve" }),
    apiKeyProvider: () => "",
  });
  const res502 = makeMockRes();
  await handlerNoKey(
    {
      method: "POST",
      headers: { authorization: "Bearer token" },
      body: validBuildFlowBody(),
    },
    res502
  );
  assert.equal(res502.statusCode, 502);
  assert.deepEqual(res502.payload, { error: "upstream_unavailable" });
  assert.equal(db.store.get("yoga_ai_quota/uid-preserve"), undefined);
});

test("enforces App Check and appId allowlist when enabled and refunds quota on upstream 502", async () => {
  const db = makeMockDb();
  const handler = createYogaAiProxyHandler({
    db,
    verifyIdToken: async () => ({ uid: "uid-appcheck" }),
    verifyAppCheckToken: async (token) => {
      if (token === "wrong-app-token") {
        return { appId: "1:123:ios:other-app" };
      }
      if (token === "missing-appid-token") {
        return {};
      }
      if (token !== "valid-appcheck") {
        throw new Error("bad app check");
      }
      return { appId: EXPECTED_APP_ID };
    },
    enforceAppCheck: true,
    apiKeyProvider: () => "secret-or-key",
    fetchImpl: async () => ({ ok: false, status: 503 }),
  });

  const wrongAppRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: {
        authorization: "Bearer token",
        "x-firebase-appcheck": "wrong-app-token",
        "x-device-install-id": "11111111-2222-3333-4444-555555555555",
      },
      body: validBuildFlowBody(),
    },
    wrongAppRes
  );
  assert.equal(wrongAppRes.statusCode, 403);
  assert.deepEqual(wrongAppRes.payload, { error: "forbidden_app_id" });

  const missingAppIdRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: {
        authorization: "Bearer token",
        "x-firebase-appcheck": "missing-appid-token",
        "x-device-install-id": "11111111-2222-3333-4444-555555555555",
      },
      body: validBuildFlowBody(),
    },
    missingAppIdRes
  );
  assert.equal(missingAppIdRes.statusCode, 403);
  assert.deepEqual(missingAppIdRes.payload, { error: "forbidden_app_id" });

  const missingDeviceIdRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token", "x-firebase-appcheck": "valid-appcheck" },
      body: validBuildFlowBody(),
    },
    missingDeviceIdRes
  );
  assert.equal(missingDeviceIdRes.statusCode, 400);
  assert.deepEqual(missingDeviceIdRes.payload, { error: "invalid_device_id" });

  const missingAppCheckRes = makeMockRes();
  await handler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    missingAppCheckRes
  );
  assert.equal(missingAppCheckRes.statusCode, 401);
  assert.deepEqual(missingAppCheckRes.payload, { error: "unauthorized_app_check" });

  const badAppCheckRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: { authorization: "Bearer token", "x-firebase-appcheck": "bad" },
      body: validBuildFlowBody(),
    },
    badAppCheckRes
  );
  assert.equal(badAppCheckRes.statusCode, 401);

  const validButUpstream502Res = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: {
        authorization: "Bearer token",
        "x-firebase-appcheck": "valid-appcheck",
        "x-device-install-id": "11111111-2222-3333-4444-555555555555",
      },
      body: validBuildFlowBody(),
    },
    validButUpstream502Res
  );
  assert.equal(validButUpstream502Res.statusCode, 502);
  assert.equal(db.store.get("yoga_ai_quota/uid-appcheck").count, 0);
});

test("enforces App Check by default and stops retrying when overall deadline budget expires", async () => {
  const defaultHandler = createYogaAiProxyHandler({
    db: makeMockDb(),
    verifyIdToken: async () => ({ uid: "uid-default" }),
    verifyAppCheckToken: async () => ({ appId: EXPECTED_APP_ID }),
    apiKeyProvider: () => "secret-or-key",
  });
  const missingTokenRes = makeMockRes();
  await defaultHandler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    missingTokenRes
  );
  assert.equal(missingTokenRes.statusCode, 401);
  assert.deepEqual(missingTokenRes.payload, { error: "unauthorized_app_check" });

  const db = makeMockDb();
  let calls = 0;
  const deadlineHandler = createYogaAiProxyHandler({
    db,
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: "uid-deadline" }),
    apiKeyProvider: () => "key1,key2",
    overallTimeoutMs: 500,
    fetchImpl: async () => {
      calls += 1;
      return { ok: false, status: 503 };
    },
  });
  const res = makeMockRes();
  await deadlineHandler(
    { method: "POST", headers: { authorization: "Bearer token" }, body: validBuildFlowBody() },
    res
  );
  assert.equal(res.statusCode, 502);
  assert.equal(calls, 0);
  assert.equal(db.store.get("yoga_ai_quota/uid-deadline").count, 0);
});

test("enforces daily quota across anonymous uid resets via X-Device-Install-ID", async () => {
  const db = makeMockDb();
  let currentUid = "uid-original";
  const handler = createYogaAiProxyHandler({
    db,
    enforceAppCheck: false,
    verifyIdToken: async () => ({ uid: currentUid }),
    apiKeyProvider: () => "secret-ds-key",
    nowProvider: () => new Date("2026-12-16T12:00:00.000Z"),
    fetchImpl: async () => ({
      ok: true,
      async json() {
        return {
          choices: [
            {
              message: {
                content: JSON.stringify({
                  title: "Steady Flow",
                  rationale: "Calm sequence.",
                  poseKeys: ["cat_cow", "downward_dog", "balasana"],
                  breathKey: "breath.coherent",
                }),
              },
            },
          ],
        };
      },
    }),
  });

  const installId = "11111111-2222-3333-4444-555555555555";
  for (let i = 0; i < DAILY_QUOTA_LIMIT; i += 1) {
    const res = makeMockRes();
    await handler(
      {
        method: "POST",
        headers: {
          authorization: "Bearer token",
          "x-device-install-id": installId,
        },
        body: validBuildFlowBody(),
      },
      res
    );
    assert.equal(res.statusCode, 200);
  }

  // Simulate user wiping data and getting a fresh anonymous UID on same device
  currentUid = "uid-after-reset";
  const resetBypassRes = makeMockRes();
  await handler(
    {
      method: "POST",
      headers: {
        authorization: "Bearer token",
        "x-device-install-id": installId,
      },
      body: validBuildFlowBody(),
    },
    resetBypassRes
  );
  assert.equal(resetBypassRes.statusCode, 429);
  assert.deepEqual(resetBypassRes.payload, { error: "rate_limit_exceeded" });
});
