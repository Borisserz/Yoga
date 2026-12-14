const DAILY_QUOTA_LIMIT = 15;
const DEEPSEEK_API_URL = "https://api.deepseek.com/chat/completions";
const DEEPSEEK_MODEL = "deepseek-chat";
const DEEPSEEK_TIMEOUT_MS = 10_000;
const ALLOWED_GOALS = new Set([
  "mobility",
  "strength",
  "flexibility",
  "balance",
  "stressRelief",
  "energy",
  "sleep",
]);

function extractBearerToken(req) {
  const header =
    typeof req.get === "function"
      ? req.get("authorization")
      : req.headers?.authorization ?? req.headers?.Authorization;
  if (typeof header !== "string") {
    return null;
  }
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    return null;
  }
  const token = match[1].trim();
  return token.length > 0 ? token : null;
}

function parseJsonBody(rawBody) {
  if (rawBody && typeof rawBody === "object" && !Array.isArray(rawBody) && !Buffer.isBuffer(rawBody)) {
    return rawBody;
  }
  if (typeof rawBody === "string") {
    try {
      const parsed = JSON.parse(rawBody);
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch {
      return null;
    }
  }
  return null;
}

function normalizeStringArray(value, { minLength, maxLength, maxItemLength }) {
  if (!Array.isArray(value) || value.length < minLength || value.length > maxLength) {
    return null;
  }
  const seen = new Set();
  const normalized = [];
  for (const item of value) {
    if (typeof item !== "string") {
      return null;
    }
    const trimmed = item.trim();
    if (!trimmed || trimmed.length > maxItemLength) {
      return null;
    }
    if (!seen.has(trimmed)) {
      seen.add(trimmed);
      normalized.push(trimmed);
    }
  }
  return normalized.length >= minLength ? normalized : null;
}

function validateBuildFlowPayload(body) {
  if (typeof body.goal !== "string") {
    return null;
  }
  const goal = body.goal.trim();
  if (!ALLOWED_GOALS.has(goal)) {
    return null;
  }

  const focusZones = normalizeStringArray(body.focusZones, {
    minLength: 0,
    maxLength: 7,
    maxItemLength: 40,
  });
  if (!focusZones) {
    return null;
  }

  if (!Number.isInteger(body.level) || body.level < 1 || body.level > 3) {
    return null;
  }
  if (
    !Number.isInteger(body.durationMinutes) ||
    body.durationMinutes < 5 ||
    body.durationMinutes > 45
  ) {
    return null;
  }
  if (typeof body.includeBreathing !== "boolean") {
    return null;
  }
  if (body.locale !== "en" && body.locale !== "ru") {
    return null;
  }

  const allowedPoseKeys = normalizeStringArray(body.allowedPoseKeys, {
    minLength: 1,
    maxLength: 64,
    maxItemLength: 64,
  });
  if (!allowedPoseKeys) {
    return null;
  }

  const allowedBreathKeys = normalizeStringArray(body.allowedBreathKeys, {
    minLength: 0,
    maxLength: 16,
    maxItemLength: 64,
  });
  if (!allowedBreathKeys) {
    return null;
  }

  return {
    mode: "build_flow",
    goal,
    focusZones,
    level: body.level,
    durationMinutes: body.durationMinutes,
    includeBreathing: body.includeBreathing,
    locale: body.locale,
    allowedPoseKeys,
    allowedBreathKeys,
  };
}

function validateJournalReflectionPayload(body) {
  if (body.locale !== "en" && body.locale !== "ru") {
    return null;
  }
  if (!Array.isArray(body.entries) || body.entries.length === 0 || body.entries.length > 7) {
    return null;
  }

  const normalizedEntries = [];
  for (const entry of body.entries) {
    if (!entry || typeof entry !== "object" || Array.isArray(entry)) {
      return null;
    }
    if (typeof entry.moodKey !== "string" || typeof entry.excerpt !== "string") {
      return null;
    }
    const moodKey = entry.moodKey.trim();
    const excerpt = entry.excerpt.trim();
    if (!moodKey || moodKey.length > 40 || excerpt.length > 280) {
      return null;
    }
    normalizedEntries.push({ moodKey, excerpt });
  }

  return {
    mode: "journal_reflection",
    locale: body.locale,
    entries: normalizedEntries,
  };
}

function buildMessagesForPayload(payload) {
  const languageLabel = payload.locale === "ru" ? "Russian" : "English";

  if (payload.mode === "build_flow") {
    return [
      {
        role: "system",
        content:
          "You are an expert yoga sequence planner. Respond ONLY with a valid JSON object matching: " +
          '{"title": string, "rationale": string, "poseKeys": string[], "breathKey": string|null}. ' +
          "Use ONLY pose keys present in allowedPoseKeys and at most one breath key present in allowedBreathKeys (or null). " +
          `Write title and rationale in ${languageLabel}.`,
      },
      {
        role: "user",
        content: JSON.stringify({
          goal: payload.goal,
          focusZones: payload.focusZones,
          level: payload.level,
          durationMinutes: payload.durationMinutes,
          includeBreathing: payload.includeBreathing,
          locale: payload.locale,
          allowedPoseKeys: payload.allowedPoseKeys,
          allowedBreathKeys: payload.allowedBreathKeys,
        }),
      },
    ];
  }

  return [
    {
      role: "system",
      content:
        "You are a warm, concise mindfulness coach. Respond ONLY with a valid JSON object matching: " +
        '{"reflection": string, "suggestedFocus": string|null}. ' +
        `Write reflection (2-3 gentle sentences) and suggestedFocus (short 2-5 word practice focus or null) in ${languageLabel}.`,
    },
    {
      role: "user",
      content: JSON.stringify({
        locale: payload.locale,
        entries: payload.entries,
      }),
    },
  ];
}

function sanitizeBuildFlowResult(parsed, payload) {
  if (
    !parsed ||
    typeof parsed !== "object" ||
    Array.isArray(parsed) ||
    typeof parsed.title !== "string" ||
    typeof parsed.rationale !== "string" ||
    !Array.isArray(parsed.poseKeys)
  ) {
    return null;
  }

  const allowedPoseSet = new Set(payload.allowedPoseKeys);
  const seen = new Set();
  const poseKeys = [];
  for (const rawKey of parsed.poseKeys) {
    if (typeof rawKey !== "string") {
      continue;
    }
    const key = rawKey.trim();
    if (allowedPoseSet.has(key) && !seen.has(key)) {
      seen.add(key);
      poseKeys.push(key);
    }
  }

  const allowedBreathSet = new Set(payload.allowedBreathKeys);
  let breathKey = null;
  if (payload.includeBreathing && typeof parsed.breathKey === "string") {
    const trimmedBreath = parsed.breathKey.trim();
    if (allowedBreathSet.has(trimmedBreath)) {
      breathKey = trimmedBreath;
    }
  }

  return {
    title: parsed.title.trim().slice(0, 120),
    rationale: parsed.rationale.trim().slice(0, 400),
    poseKeys,
    breathKey,
  };
}

function sanitizeJournalReflectionResult(parsed) {
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    return null;
  }
  if (typeof parsed.reflection !== "string") {
    return null;
  }
  const reflection = parsed.reflection.trim().slice(0, 600);
  if (!reflection) {
    return null;
  }

  let suggestedFocus = null;
  if (typeof parsed.suggestedFocus === "string") {
    const trimmedFocus = parsed.suggestedFocus.trim().slice(0, 100);
    if (trimmedFocus) {
      suggestedFocus = trimmedFocus;
    }
  }

  return {
    reflection,
    suggestedFocus,
  };
}

async function consumeDailyQuota({ db, uid, now }) {
  const dateKey = now.toISOString().slice(0, 10);
  const quotaRef = db.collection("yoga_ai_quota").doc(uid);

  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(quotaRef);
    const data = snapshot?.exists ? snapshot.data() ?? {} : {};
    const currentCount =
      data.date === dateKey && Number.isInteger(data.count) && data.count >= 0
        ? data.count
        : 0;

    if (currentCount >= DAILY_QUOTA_LIMIT) {
      return { allowed: false, count: currentCount };
    }

    const nextCount = currentCount + 1;
    tx.set(
      quotaRef,
      {
        date: dateKey,
        count: nextCount,
        updatedAt: now.toISOString(),
      },
      { merge: true }
    );
    return { allowed: true, count: nextCount };
  });
}

async function callDeepSeek({ fetchImpl, apiKey, messages }) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), DEEPSEEK_TIMEOUT_MS);

  try {
    const response = await fetchImpl(DEEPSEEK_API_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: DEEPSEEK_MODEL,
        temperature: 0.4,
        response_format: { type: "json_object" },
        messages,
      }),
      signal: controller.signal,
    });

    if (!response || !response.ok) {
      return null;
    }

    const envelope = await response.json();
    const content = envelope?.choices?.[0]?.message?.content;
    if (typeof content !== "string" || !content.trim()) {
      return null;
    }

    return JSON.parse(content);
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

function createYogaAiProxyHandler({
  db,
  verifyIdToken,
  fetchImpl = globalThis.fetch,
  apiKeyProvider = () => process.env.DEEPSEEK_API_KEY,
  nowProvider = () => new Date(),
} = {}) {
  return async (req, res) => {
    if (req.method !== "POST") {
      return res.status(405).json({ error: "method_not_allowed" });
    }

    const token = extractBearerToken(req);
    if (!token) {
      return res.status(401).json({ error: "unauthorized" });
    }

    let uid;
    try {
      const decoded = await verifyIdToken(token);
      uid = decoded?.uid;
    } catch {
      uid = null;
    }
    if (typeof uid !== "string" || !uid.trim()) {
      return res.status(401).json({ error: "unauthorized" });
    }

    const body = parseJsonBody(req.body);
    if (!body) {
      return res.status(400).json({ error: "invalid_request" });
    }

    let payload = null;
    if (body.mode === "build_flow") {
      payload = validateBuildFlowPayload(body);
    } else if (body.mode === "journal_reflection") {
      payload = validateJournalReflectionPayload(body);
    }
    if (!payload) {
      return res.status(400).json({ error: "invalid_request" });
    }

    const rawApiKey = typeof apiKeyProvider === "function" ? apiKeyProvider() : "";
    const apiKey = typeof rawApiKey === "string" ? rawApiKey.trim() : "";
    if (!apiKey || typeof fetchImpl !== "function") {
      return res.status(502).json({ error: "upstream_unavailable" });
    }

    const quota = await consumeDailyQuota({ db, uid, now: nowProvider() });
    if (!quota.allowed) {
      return res.status(429).json({ error: "rate_limit_exceeded" });
    }

    const parsed = await callDeepSeek({
      fetchImpl,
      apiKey,
      messages: buildMessagesForPayload(payload),
    });
    if (!parsed) {
      return res.status(502).json({ error: "upstream_failed" });
    }

    const sanitized =
      payload.mode === "build_flow"
        ? sanitizeBuildFlowResult(parsed, payload)
        : sanitizeJournalReflectionResult(parsed);
    if (!sanitized) {
      return res.status(502).json({ error: "upstream_invalid_json" });
    }
    if (payload.mode === "build_flow" && sanitized.poseKeys.length < 3) {
      return res.status(502).json({ error: "invalid_ai_response" });
    }

    return res.status(200).json(sanitized);
  };
}

module.exports = {
  ALLOWED_GOALS,
  DAILY_QUOTA_LIMIT,
  DEEPSEEK_API_URL,
  DEEPSEEK_MODEL,
  DEEPSEEK_TIMEOUT_MS,
  createYogaAiProxyHandler,
};
