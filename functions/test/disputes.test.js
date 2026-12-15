const test = require("node:test");
const assert = require("node:assert/strict");
const d = require("../disputes");

const H = 60 * 60 * 1000;
const T0 = Date.parse("2026-12-15T12:00:00Z");
const base = () => ({
  userId: "owner",
  statu: 2,
  feedResult: 1,
  likeList: [{ userId: "a", pegCount: 10 }, { userId: "b", pegCount: 10 }],
  unlikeList: [{ userId: "c", pegCount: 10 }, { userId: "d", pegCount: 10 }, { userId: "e", pegCount: 10 }],
  disputeWindowEndsAt: new Date(T0 + 24 * H).toISOString(),
});
const dispute = (toldya, userId, nowMs = T0 + H, reason = "Kaynak yanlış okunmuş") =>
  d.buildDispute({ key: "t", toldya, userId, reason, nowMs, statuOk: 2 });

test("threshold: at least 3 or 20% of participants, never more than participants", () => {
  assert.equal(d.disputeThreshold(1), 1);
  assert.equal(d.disputeThreshold(2), 2);
  assert.equal(d.disputeThreshold(5), 3);
  assert.equal(d.disputeThreshold(30), 6);
  assert.equal(d.disputeThreshold(0), 1);
});

test("resolution needs a note; source must be http(s)", () => {
  assert.throws(() => d.resolutionFields({ note: "kısa", nowMs: T0 }), /note_too_short/);
  assert.throws(() => d.resolutionFields({ note: "Resmi skor 2-1", sourceUrl: "javascript:alert(1)", nowMs: T0 }), /source_invalid/);
  const f = d.resolutionFields({ note: "  Resmi   skor 2-1 bitti ", sourceUrl: "https://tff.org/mac/1", nowMs: T0 });
  assert.equal(f.resolutionNote, "Resmi skor 2-1 bitti");
  assert.equal(f.resolutionSourceUrl, "https://tff.org/mac/1");
  assert.equal(f.disputeWindowEndsAt, "2026-12-16T12:00:00.000Z");
  assert.equal(d.resolutionFields({ note: "Resmi skor 2-1", sourceUrl: "", nowMs: T0 }).resolutionSourceUrl, null);
});

test("distribution waits for the window and for reviews; legacy items do not wait", () => {
  const t = base();
  assert.equal(d.disputeHoldReason(t, T0 + H), "dispute_window_open");
  assert.equal(d.disputeHoldReason(t, T0 + 25 * H), null);
  assert.equal(d.disputeHoldReason({ ...t, disputeStatus: "review" }, T0 + 25 * H), "under_review");
  assert.equal(d.disputeHoldReason({ statu: 2, feedResult: 1 }, T0), null);
});

test("only participants other than the owner can dispute, once, inside the window", () => {
  const t = base();
  assert.throws(() => dispute(t, "owner"), /is_owner/);
  assert.throws(() => dispute(t, "stranger"), /not_participant/);
  assert.throws(() => dispute(t, "c", T0 + 24 * H), /window_closed/);
  assert.throws(() => dispute(t, "c", T0 + H, "no"), /reason_too_short/);
  assert.throws(() => dispute({ ...t, distributionDone: true }, "c"), /already_distributed/);
  assert.throws(() => dispute({ ...t, statu: 5 }, "c"), /not_resolved/);
  const r = dispute(t, "c");
  assert.equal(r.disputeCount, 1);
  assert.equal(r.updates["toldya/t/disputes/c"].reason, "Kaynak yanlış okunmuş");
  assert.throws(() => dispute({ ...t, disputes: { c: {} } }, "c"), /already_disputed/);
});

test("reaching the threshold puts the prediction under review", () => {
  const t = { ...base(), disputes: { c: {}, d: {} } };
  const r = dispute(t, "e");
  assert.equal(r.threshold, 3);
  assert.equal(r.triggersReview, true);
  assert.equal(r.updates["toldya/t/disputeStatus"], "review");
});

test("admin review: uphold keeps the result, overturn flips it; both close the window", () => {
  const t = { ...base(), disputeStatus: "review" };
  const args = { key: "t", toldya: t, note: "Kaynak tekrar kontrol edildi", adminId: "adm", nowMs: T0 + 2 * H, like: 1, unlike: 2 };
  const up = d.buildReviewDecision({ ...args, decision: "uphold" });
  assert.equal(up["toldya/t/disputeStatus"], "upheld");
  assert.equal(up["toldya/t/feedResult"], undefined);
  assert.equal(up["toldya/t/disputeWindowEndsAt"], new Date(T0 + 2 * H).toISOString());
  const over = d.buildReviewDecision({ ...args, decision: "overturn" });
  assert.equal(over["toldya/t/feedResult"], 2);
  assert.equal(over["toldya/t/previousFeedResult"], 1);
  assert.throws(() => d.buildReviewDecision({ ...args, toldya: base(), decision: "uphold" }), /not_under_review/);
  assert.throws(() => d.buildReviewDecision({ ...args, decision: "maybe" }), /invalid_decision/);
});

test("after a review decision, no more disputes", () => {
  assert.throws(() => dispute({ ...base(), disputeStatus: "upheld" }, "c"), /window_closed/);
});
