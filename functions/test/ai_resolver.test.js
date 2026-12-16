const test = require("node:test");
const assert = require("node:assert/strict");
const ai = require("../ai_resolver");
const { runAiResolutionLogic } = require("../ai_resolution_job");
const { askAgent, requestParams } = require("../ai_agent");

const H = 60 * 60 * 1000;
const END = Date.parse("2026-12-10T18:00:00Z");
const NOW = END + 2 * H;
const C = { FEED_RESULT_LIKE: 1, FEED_RESULT_UNLIKE: 2, STATU_OK: 2 };
const SRC = "https://www.tff.org/mac/123";

const locked = (extra = {}) => ({
  description: "Galatasaray bu akşam Fenerbahçe'yi yener mi?",
  userId: "owner",
  statu: 5,
  endDate: new Date(END).toISOString(),
  createdAt: "2026-12-01T10:00:00Z",
  ...extra,
});

// --- Sahte RTDB: ref(path).once/update/set/transaction ---
function fakeDb(initial) {
  const root = JSON.parse(JSON.stringify(initial));
  const parts = (p) => p.split("/").filter(Boolean);
  const get = (p) => parts(p).reduce((o, k) => (o == null ? undefined : o[k]), root);
  const put = (p, v) => {
    const ks = parts(p);
    let o = root;
    for (const k of ks.slice(0, -1)) o = o[k] ??= {};
    if (v == null) delete o[ks.at(-1)];
    else o[ks.at(-1)] = JSON.parse(JSON.stringify(v));
  };
  return {
    root,
    ref: (p) => ({
      once: async () => ({ val: () => (get(p) === undefined ? null : JSON.parse(JSON.stringify(get(p)))) }),
      set: async (v) => put(p, v),
      update: async (obj) => {
        for (const [k, v] of Object.entries(obj)) put(`${p}/${k}`, v);
      },
      transaction: async (fn) => {
        const cur = get(p);
        const next = fn(cur === undefined ? null : JSON.parse(JSON.stringify(cur)));
        if (next === undefined) return { committed: false };
        put(p, next);
        return { committed: true };
      },
    }),
  };
}

const agentReturning = (toolInput, urls = [SRC]) => {
  const calls = [];
  const fn = async (args) => {
    calls.push(args);
    return { toolInput, seenUrls: new Set(urls), model: "claude-opus-5-5", usage: { input_tokens: 100, output_tokens: 50 } };
  };
  fn.calls = calls;
  return fn;
};
const YES = { verdict: "yes", confidence: 0.95, reason: "Maç 2-1 Galatasaray galibiyetiyle bitti (TFF).", source_url: SRC };

test("config: bad or missing values fall back to safe suggest mode", () => {
  assert.equal(ai.normalizeConfig(null).mode, "suggest");
  assert.equal(ai.normalizeConfig({ mode: "yolo" }).mode, "suggest");
  const c = ai.normalizeConfig({ mode: "auto", minConfidence: 0.1, maxPerRun: 999 });
  assert.equal(c.mode, "auto");
  assert.equal(c.minConfidence, 0.5);
  assert.equal(c.maxPerRun, 10);
});

test("candidates: only locked, unresolved, ended predictions after the grace delay", () => {
  const cfg = ai.normalizeConfig(null);
  assert.equal(ai.skipReason(locked(), NOW, cfg), null);
  assert.equal(ai.skipReason(locked({ feedResult: 1 }), NOW, cfg), "already_resolved");
  assert.equal(ai.skipReason(locked({ statu: 0 }), NOW, cfg), "not_locked");
  assert.equal(ai.skipReason(locked({ parentkey: "p" }), NOW, cfg), "comment");
  assert.equal(ai.skipReason(locked(), END + 10 * 60 * 1000, cfg), "too_early");
  assert.equal(ai.skipReason(locked(), END + 10 * 60 * 1000, cfg, { force: true }), null);
  const running = { status: "running", claimedAt: new Date(NOW - 60 * 1000).toISOString() };
  assert.equal(ai.skipReason(locked({ aiResolution: running }), NOW, cfg, { force: true }), "running");
  const stale = { status: "running", claimedAt: new Date(NOW - H).toISOString(), attempts: 1, lastAttemptAt: new Date(NOW - 7 * H).toISOString() };
  assert.equal(ai.skipReason(locked({ aiResolution: stale }), NOW, cfg), null);
});

test("candidates: unclear verdicts are retried later, up to maxAttempts; decisive suggestions wait for admin", () => {
  const cfg = ai.normalizeConfig(null);
  const unclear = (attempts, agoH) => ({ status: "done", verdict: "unclear", action: "needs_admin", attempts, lastAttemptAt: new Date(NOW - agoH * H).toISOString() });
  assert.equal(ai.skipReason(locked({ aiResolution: unclear(1, 1) }), NOW, cfg), "retry_later");
  assert.equal(ai.skipReason(locked({ aiResolution: unclear(1, 7) }), NOW, cfg), null);
  assert.equal(ai.skipReason(locked({ aiResolution: unclear(3, 7) }), NOW, cfg), "max_attempts");
  assert.equal(ai.skipReason(locked({ aiResolution: { status: "done", verdict: "yes", action: "suggest", attempts: 1 } }), NOW, cfg), "awaiting_admin");
});

test("prompt keeps user text inside a tag and includes criteria, source and dates", () => {
  const p = ai.buildUserPrompt(
    locked({ resolutionCriteria: "Normal süre sonucu geçerli", resolutionCriteriaSourceUrl: SRC }),
    new Date(NOW).toISOString(),
  );
  assert.match(p, /<tahmin>\nSoru: Galatasaray bu akşam Fenerbahçe'yi yener mi\?/);
  assert.match(p, /Sonuç kriteri \(tahmini açan yazdı\): Normal süre sonucu geçerli/);
  assert.match(p, /Önerilen kaynak: https:\/\/www\.tff\.org\/mac\/123/);
  assert.match(p, /Bitiş anı \(UTC\): 2026-12-10T18:00:00.000Z/);
});

test("collectUrls finds result, citation and fetch URLs, skips encrypted blobs", () => {
  const urls = ai.collectUrls([
    { type: "web_search_tool_result", content: [{ type: "web_search_result", url: "https://a.com/x", encrypted_content: "zzz" }] },
    { type: "text", text: "...", citations: [{ url: "https://b.com/y" }] },
    { type: "web_fetch_tool_result", content: { type: "web_fetch_result", url: "https://c.com/z" } },
    { type: "text", text: "javascript:alert(1)", citations: [{ url: "javascript:alert(1)" }] },
  ]);
  assert.deepEqual([...urls].sort(), ["https://a.com/x", "https://b.com/y", "https://c.com/z"]);
});

test("parseVerdict: invented links are flagged, garbage becomes unclear", () => {
  const seen = new Set(["https://tff.org/mac/123/"]);
  assert.equal(ai.parseVerdict(YES, seen).sourceSeen, true, "www and trailing slash ignored");
  assert.equal(ai.parseVerdict({ ...YES, source_url: "https://tff.org/uydurma" }, seen).sourceSeen, false);
  assert.equal(ai.parseVerdict({ ...YES, source_url: "javascript:alert(1)" }, seen).sourceUrl, null);
  const bad = ai.parseVerdict(null, seen);
  assert.equal(bad.verdict, "unclear");
  assert.equal(bad.confidence, 0);
  assert.equal(ai.parseVerdict({ ...YES, verdict: "maybe", confidence: 7 }, seen).verdict, "unclear");
  assert.equal(ai.parseVerdict({ ...YES, confidence: 7 }, seen).confidence, 1);
});

test("decideAction: auto only with high confidence and a source the agent actually saw", () => {
  const seen = new Set([SRC]);
  const auto = ai.normalizeConfig({ mode: "auto" });
  const suggest = ai.normalizeConfig({ mode: "suggest" });
  assert.equal(ai.decideAction(ai.parseVerdict(YES, seen), suggest), "suggest");
  assert.equal(ai.decideAction(ai.parseVerdict(YES, seen), auto), "auto_resolve");
  assert.equal(ai.decideAction(ai.parseVerdict({ ...YES, confidence: 0.6 }, seen), auto), "needs_admin");
  assert.equal(ai.decideAction(ai.parseVerdict({ ...YES, source_url: "" }, seen), auto), "needs_admin");
  assert.equal(ai.decideAction(ai.parseVerdict({ ...YES, source_url: "https://x.com/fake" }, seen), auto), "needs_admin");
  assert.equal(ai.decideAction(ai.parseVerdict({ ...YES, verdict: "unclear" }, seen), auto), "needs_admin");
});

test("job (suggest mode): writes the AI verdict but never the result", async () => {
  const db = fakeDb({ toldya: { t1: locked(), t2: locked({ feedResult: 1, statu: 2 }) } });
  const agent = agentReturning(YES);
  const out = await runAiResolutionLogic({ db, askAgent: agent, nowMs: NOW, constants: C });
  assert.equal(out.mode, "suggest");
  assert.equal(agent.calls.length, 1);
  const t1 = db.root.toldya.t1;
  assert.equal(t1.feedResult, undefined);
  assert.equal(t1.statu, 5);
  assert.equal(t1.aiResolution.verdict, "yes");
  assert.equal(t1.aiResolution.action, "suggest");
  assert.equal(t1.aiResolution.attempts, 1);
  assert.equal(t1.aiResolution.sourceSeen, true);
});

test("job (auto mode): resolves through the normal path and opens the dispute window", async () => {
  const db = fakeDb({ settings: { aiResolver: { mode: "auto" } }, toldya: { t1: locked() } });
  await runAiResolutionLogic({ db, askAgent: agentReturning(YES), nowMs: NOW, constants: C });
  const t1 = db.root.toldya.t1;
  assert.equal(t1.feedResult, 1);
  assert.equal(t1.statu, 2);
  assert.equal(t1.resolutionSource, "ai_agent");
  assert.equal(t1.resolutionBy, "ai:claude-opus-5-5");
  assert.equal(t1.resolutionSourceUrl, SRC);
  assert.equal(t1.disputeWindowEndsAt, new Date(NOW + 24 * H).toISOString());
  assert.equal(t1.disputeCount, 0);
  assert.equal(t1.aiResolution.action, "auto_resolve");
});

test("job (auto mode): a 'no' verdict maps to feedResult 2; weak verdicts stay with admin", async () => {
  const db = fakeDb({ settings: { aiResolver: { mode: "auto" } }, toldya: { t1: locked() } });
  await runAiResolutionLogic({ db, askAgent: agentReturning({ ...YES, verdict: "no" }), nowMs: NOW, constants: C });
  assert.equal(db.root.toldya.t1.feedResult, 2);

  const db2 = fakeDb({ settings: { aiResolver: { mode: "auto" } }, toldya: { t1: locked() } });
  await runAiResolutionLogic({ db: db2, askAgent: agentReturning({ ...YES, confidence: 0.7 }), nowMs: NOW, constants: C });
  assert.equal(db2.root.toldya.t1.feedResult, undefined);
  assert.equal(db2.root.toldya.t1.aiResolution.action, "needs_admin");
});

test("job: off mode does nothing; agent errors are recorded and retried later", async () => {
  const off = fakeDb({ settings: { aiResolver: { mode: "off" } }, toldya: { t1: locked() } });
  const agent = agentReturning(YES);
  await runAiResolutionLogic({ db: off, askAgent: agent, nowMs: NOW, constants: C });
  assert.equal(agent.calls.length, 0);

  const db = fakeDb({ toldya: { t1: locked() } });
  const failing = async () => {
    throw new Error("overloaded");
  };
  const out = await runAiResolutionLogic({ db, askAgent: failing, nowMs: NOW, constants: C });
  assert.equal(out.results[0].error, true);
  assert.equal(db.root.toldya.t1.aiResolution.status, "error");
  const cfg = ai.normalizeConfig(null);
  assert.equal(ai.skipReason(db.root.toldya.t1, NOW + H, cfg), "retry_later");
  assert.equal(ai.skipReason(db.root.toldya.t1, NOW + 7 * H, cfg), null);
});

test("job: respects maxPerRun (oldest first) and the start-time budget", async () => {
  const t = (h) => locked({ endDate: new Date(END - h * H).toISOString() });
  const db = fakeDb({ settings: { aiResolver: { maxPerRun: 2 } }, toldya: { a: t(1), b: t(5), c: t(3) } });
  const agent = agentReturning(YES);
  await runAiResolutionLogic({ db, askAgent: agent, nowMs: NOW, constants: C });
  assert.deepEqual(agent.calls.map((c) => c.toldya.endDate), [t(5).endDate, t(3).endDate]);

  let now = 0;
  const db2 = fakeDb({ toldya: { a: t(1), b: t(2) } });
  const slow = async (args) => {
    now += 6 * 60 * 1000;
    return agentReturning(YES)(args);
  };
  const out = await runAiResolutionLogic({ db: db2, askAgent: slow, nowMs: NOW, constants: C, clock: () => now });
  assert.equal(out.processed, 1);
  assert.equal(out.results[1].skipped, "time_budget");
});

test("job (admin on-demand): runs one prediction even before the grace delay", async () => {
  const db = fakeDb({ toldya: { t1: locked() } });
  const agent = agentReturning(YES);
  const out = await runAiResolutionLogic({ db, askAgent: agent, nowMs: END + 60 * 1000, onlyKey: "t1", constants: C });
  assert.equal(out.processed, 1);
  const out2 = await runAiResolutionLogic({ db, askAgent: agent, nowMs: END, onlyKey: "missing", constants: C });
  assert.equal(out2.results[0].skipped, "missing");
});

// --- Ajan döngüsü (sahte Anthropic istemcisi) ---
function fakeClient(responses) {
  const sent = [];
  return {
    sent,
    beta: {
      messages: {
        create: async (params) => {
          sent.push(JSON.parse(JSON.stringify(params)));
          return responses.shift();
        },
      },
    },
  };
}
const usage = { input_tokens: 10, output_tokens: 5, server_tool_use: { web_search_requests: 1 } };

test("agent: request uses Opus 5.5, web tools, strict verdict tool, no forced tool choice", () => {
  const p = requestParams([]);
  assert.equal(p.model, "claude-opus-5-5");
  assert.deepEqual(p.tool_choice, { type: "auto" });
  assert.deepEqual(p.tools.map((t) => t.name), ["web_search", "web_fetch", "submit_verdict"]);
  assert.equal(p.tools[2].strict, true);
  assert.equal(p.fallbacks, "default");
});

test("agent: continues after pause_turn, collects seen URLs and returns the verdict", async () => {
  const client = fakeClient([
    { stop_reason: "pause_turn", model: "claude-opus-5-5", usage, content: [{ type: "web_search_tool_result", content: [{ type: "web_search_result", url: SRC }] }] },
    { stop_reason: "tool_use", model: "claude-opus-5-5", usage, content: [{ type: "tool_use", name: "submit_verdict", id: "x", input: YES }] },
  ]);
  const r = await askAgent({ toldya: locked(), nowIso: new Date(NOW).toISOString(), client });
  assert.equal(client.sent.length, 2);
  assert.equal(client.sent[1].messages.at(-1).role, "assistant");
  assert.deepEqual(r.toolInput, YES);
  assert.ok(r.seenUrls.has(SRC));
  assert.equal(r.usage.server_tool_use.web_search_requests, 2);
});

test("agent: nudges once if no verdict, gives up on refusal", async () => {
  const client = fakeClient([
    { stop_reason: "end_turn", usage, content: [{ type: "text", text: "Bilmiyorum" }] },
    { stop_reason: "end_turn", usage, content: [{ type: "text", text: "Yine bilmiyorum" }] },
  ]);
  const r = await askAgent({ toldya: locked(), nowIso: "x", client });
  assert.equal(client.sent.length, 2);
  assert.equal(r.toolInput, null);

  const refusing = fakeClient([{ stop_reason: "refusal", usage, content: [] }]);
  const r2 = await askAgent({ toldya: locked(), nowIso: "x", client: refusing });
  assert.equal(refusing.sent.length, 1);
  assert.equal(r2.toolInput, null);
  assert.equal(ai.parseVerdict(r2.toolInput, r2.seenUrls).verdict, "unclear");
});
