const test = require("node:test");
const assert = require("node:assert/strict");
const ac = require("../auto_cancel");
const { runAiResolutionLogic } = require("../ai_resolution_job");
const { buildCancellationMessages } = require("../notifications");

const H = 60 * 60 * 1000;
const D = 24 * H;
const END = Date.parse("2026-12-01T18:00:00Z");
const CFG = ac.normalizeConfig(null);

const locked = (extra = {}) => ({
  description: "Galatasaray bu akşam Fenerbahçe'yi yener mi?",
  userId: "owner",
  statu: 5,
  endDate: new Date(END).toISOString(),
  likeList: [{ userId: "a", pegCount: 100 }, { userId: "b", pegCount: 40 }],
  unlikeList: [{ userId: "c", pegCount: 60 }],
  ...extra,
});

// --- Sahte RTDB: once/set/update/transaction ve { ".sv": { increment } } ---
function fakeDb(initial, { beforeTransaction } = {}) {
  const root = JSON.parse(JSON.stringify(initial));
  const parts = (p) => p.split("/").filter(Boolean);
  const get = (p) => parts(p).reduce((o, k) => (o == null ? undefined : o[k]), root);
  const put = (p, v) => {
    const ks = parts(p);
    let o = root;
    for (const k of ks.slice(0, -1)) o = o[k] ??= {};
    const last = ks.at(-1);
    if (v && typeof v === "object" && v[".sv"] && v[".sv"].increment != null) {
      o[last] = (Number(o[last]) || 0) + v[".sv"].increment;
    } else if (v == null) delete o[last];
    else o[last] = JSON.parse(JSON.stringify(v));
  };
  const clone = (v) => (v === undefined ? null : JSON.parse(JSON.stringify(v)));
  return {
    root,
    ref: (p = "") => ({
      once: async () => ({ val: () => clone(get(p)) }),
      set: async (v) => put(p, v),
      update: async (obj) => {
        for (const [k, v] of Object.entries(obj)) put(p ? `${p}/${k}` : k, v);
      },
      transaction: async (fn) => {
        if (beforeTransaction) beforeTransaction(root, p);
        const next = fn(clone(get(p)));
        if (next === undefined) return { committed: false };
        put(p, next);
        return { committed: true };
      },
    }),
  };
}

test("config: on by default, 7 days; clamps afterDays to 1..60", () => {
  assert.deepEqual(ac.normalizeConfig(null), { enabled: true, afterDays: 7 });
  assert.deepEqual(ac.normalizeConfig({ enabled: false, afterDays: 3 }), { enabled: false, afterDays: 3 });
  assert.equal(ac.normalizeConfig({ afterDays: 0 }).afterDays, 1);
  assert.equal(ac.normalizeConfig({ afterDays: 999 }).afterDays, 60);
  assert.equal(ac.normalizeConfig({ afterDays: "abc" }).afterDays, 7);
});

test("eligibility: only unresolved locked predictions, N days after end, not while the AI is working", () => {
  const ok = END + 7 * D + 1;
  assert.equal(ac.cancelSkipReason(locked(), END + 6 * D, CFG), "too_early");
  assert.equal(ac.cancelSkipReason(locked(), ok, CFG), null);
  assert.equal(ac.cancelSkipReason(locked({ statu: 1 }), ok, CFG), null);
  assert.equal(ac.cancelSkipReason(locked({ feedResult: 1, statu: 2 }), ok, CFG), "already_resolved");
  assert.equal(ac.cancelSkipReason(locked({ statu: 0 }), ok, CFG), "not_awaiting_result");
  assert.equal(ac.cancelSkipReason(locked({ statu: 8 }), ok, CFG), "not_awaiting_result");
  assert.equal(ac.cancelSkipReason(locked({ parentkey: "p" }), ok, CFG), "comment");
  assert.equal(ac.cancelSkipReason(locked({ endDate: "x" }), ok, CFG), "no_end_date");
  const running = (agoMin) => locked({ aiResolution: { status: "running", claimedAt: new Date(ok - agoMin * 60000).toISOString() } });
  assert.equal(ac.cancelSkipReason(running(5), ok, CFG), "ai_running");
  assert.equal(ac.cancelSkipReason(running(30), ok, CFG), null);
});

test("refunds: per user stake summed (duplicates, object-shaped lists); nothing for zero stakes", () => {
  const r = ac.computeRefunds({
    likeList: [{ userId: "a", pegCount: 10 }, { userId: "a", pegCount: 5 }, { userId: "z", pegCount: 0 }],
    unlikeList: { k1: { userId: "b", pegCount: 7 }, k2: null },
  });
  assert.deepEqual([...r], [["a", 15], ["b", 7]]);
  const { updates, total, users } = ac.buildRefundUpdates({ key: "t1", toldya: locked(), nowIso: "N", increment: (n) => `+${n}` });
  assert.equal(total, 200);
  assert.equal(users, 3);
  assert.equal(updates["profile/a/pegCount"], "+100");
  assert.equal(updates["profile/c/pegCount"], "+60");
  assert.equal(updates["toldya/t1/refundDone"], true);
});

test("job: cancels, refunds every participant once, and a second run changes nothing", async () => {
  const db = fakeDb({
    profile: { a: { pegCount: 5 }, b: { pegCount: 0 }, c: { pegCount: 1000 } },
    toldya: {
      t1: locked(),
      fresh: locked({ endDate: new Date(END + 5 * D).toISOString() }),
      done: locked({ feedResult: 2, statu: 2 }),
    },
  });
  const now = END + 7 * D + H;
  const out = await ac.runAutoCancelLogic({ db, nowMs: now });
  assert.equal(out.cancelled, 1);
  const t1 = db.root.toldya.t1;
  assert.equal(t1.statu, 8);
  assert.equal(t1.cancelReason, "unresolved_timeout");
  assert.equal(t1.refundDone, true);
  assert.equal(t1.refundTotal, 200);
  assert.equal(t1.feedResult, undefined);
  assert.deepEqual(
    Object.fromEntries(Object.entries(db.root.profile).map(([k, v]) => [k, v.pegCount])),
    { a: 105, b: 40, c: 1060 },
  );
  assert.equal(db.root.toldya.fresh.statu, 5);
  assert.equal(db.root.toldya.done.statu, 2);

  const again = await ac.runAutoCancelLogic({ db, nowMs: now + H });
  assert.equal(again.cancelled, 0);
  assert.equal(db.root.profile.a.pegCount, 105);
});

test("job: disabled in settings → nothing is cancelled", async () => {
  const db = fakeDb({ settings: { autoCancel: { enabled: false } }, profile: { a: { pegCount: 0 } }, toldya: { t1: locked() } });
  const out = await ac.runAutoCancelLogic({ db, nowMs: END + 30 * D });
  assert.equal(out.cancelled, 0);
  assert.equal(db.root.toldya.t1.statu, 5);
  assert.equal(db.root.profile.a.pegCount, 0);
});

test("job: admin resolving between scan and cancel wins; no refund", async () => {
  const db = fakeDb(
    { profile: { a: { pegCount: 0 } }, toldya: { t1: locked() } },
    {
      beforeTransaction: (root, p) => {
        if (p === "toldya/t1") Object.assign(root.toldya.t1, { feedResult: 1, statu: 2 });
      },
    },
  );
  const out = await ac.runAutoCancelLogic({ db, nowMs: END + 8 * D });
  assert.equal(out.cancelled, 0);
  assert.equal(db.root.toldya.t1.statu, 2);
  assert.equal(db.root.profile.a.pegCount, 0);
});

test("job: an interrupted refund is resumed after the claim goes stale, never while it is fresh", async () => {
  const now = END + 8 * D;
  const cancelled = (claimAgoMin) => locked({
    statu: 8,
    cancelledAt: "x",
    refundDone: false,
    refundClaimedAt: new Date(now - claimAgoMin * 60000).toISOString(),
  });
  const db = fakeDb({ profile: { a: { pegCount: 0 } }, toldya: { stale: cancelled(20), busy: cancelled(2) } });
  const out = await ac.runAutoCancelLogic({ db, nowMs: now });
  assert.deepEqual(out.results.map((r) => [r.key, r.action]), [["stale", "refund_resumed"]]);
  assert.equal(db.root.toldya.stale.refundDone, true);
  assert.equal(db.root.toldya.busy.refundDone, false);
  assert.equal(db.root.profile.a.pegCount, 100);
});

test("AI auto-resolve does not write a result onto a prediction cancelled meanwhile", async () => {
  const SRC = "https://www.tff.org/mac/123";
  const now = END + 2 * H;
  const db = fakeDb({ settings: { aiResolver: { mode: "auto" } }, toldya: { t1: locked() } });
  const agent = async () => {
    // Ajan çalışırken tahmin iptal edildi (ör. ayar 1 güne indirildi ve eski bir işaret yüzünden).
    Object.assign(db.root.toldya.t1, { statu: 8, refundDone: true });
    return {
      toolInput: { verdict: "yes", confidence: 0.97, reason: "Maç 2-1 bitti, resmi siteye göre.", source_url: SRC },
      seenUrls: new Set([SRC]),
      model: "claude-opus-5-5",
      usage: {},
    };
  };
  await runAiResolutionLogic({ db, askAgent: agent, nowMs: now, constants: { FEED_RESULT_LIKE: 1, FEED_RESULT_UNLIKE: 2, STATU_OK: 2 } });
  const t1 = db.root.toldya.t1;
  assert.equal(t1.statu, 8);
  assert.equal(t1.feedResult, undefined);
  assert.equal(t1.aiResolution.action, "suggest");
});

test("notifications: participants hear their own refund; a non-participant owner gets a short note", () => {
  const msgs = buildCancellationMessages(locked());
  assert.deepEqual(msgs.map((m) => m.userId), ["a", "b", "c", "owner"]);
  assert.match(msgs[0].body, /100 puan/);
  assert.match(msgs[3].title, /Tahminin iptal edildi/);
  const ownerPlayed = buildCancellationMessages(locked({ unlikeList: [{ userId: "owner", pegCount: 10 }] }));
  assert.equal(ownerPlayed.filter((m) => m.userId === "owner").length, 1);
  assert.match(ownerPlayed.find((m) => m.userId === "owner").body, /10 puan/);
});
