const test = require("node:test");
const assert = require("node:assert/strict");
const { computeDistribution, involvedUserIds, sumPeg } = require("../payout");

const NOW = "2026-12-15T12:00:00.000Z";

// Testte artışları düz sayı olarak görmek için kimlik fonksiyonu.
function run(toldya, profiles, config) {
  return computeDistribution({ key: "t1", toldya, profiles, nowIso: NOW, config, increment: (n) => n });
}

test("sumPeg ignores bad entries", () => {
  assert.equal(sumPeg([{ pegCount: 10 }, { pegCount: -5 }, {}, null, "u1"]), 10);
  assert.equal(sumPeg(undefined), 0);
});

test("winners split the pool minus 5% commission, 70/30 spendable/stash", () => {
  const toldya = {
    userId: "creator",
    feedResult: 1,
    likeList: [{ userId: "a", pegCount: 100 }, { userId: "b", pegCount: 300 }],
    unlikeList: [{ userId: "c", pegCount: 600 }],
  };
  const profiles = {
    a: { pegCount: 0, stashCount: 0, currentStreak: 0 },
    b: { pegCount: 50, stashCount: 10, currentStreak: 0 },
    c: { pegCount: 0, currentStreak: 4 },
    creator: { predictorScore: 2 },
  };
  const r = run(toldya, profiles);
  assert.equal(r.totalPool, 1000);
  assert.equal(r.distributablePool, 950);
  // a: 950 * 100/400 = 237.5 -> 238; 70% = 167, stash 71
  assert.equal(r.updates["profile/a/pegCount"], 167);
  assert.equal(r.updates["profile/a/stashCount"], 71);
  // b: 950 * 300/400 = 712.5 -> 713; 70% = 499, stash 214
  assert.equal(r.updates["profile/b/pegCount"], 499);
  assert.equal(r.updates["profile/b/stashCount"], 214);
  assert.equal(r.updates["profile/a/rank"], 25 + 3);
  assert.equal(r.updates["profile/b/rank"], 75 + 3);
  assert.equal(r.updates["profile/a/currentStreak"], 1);
  assert.equal(r.updates["profile/c/currentStreak"], 0);
  assert.equal(r.updates["profile/c/pegCount"], undefined);
  assert.equal(r.updates["profile/creator/predictorScore"], 1);
  assert.equal(r.updates["toldya/t1/distributionDone"], true);
});

test("payouts never exceed the distributable pool by more than rounding", () => {
  const likeList = [];
  for (let i = 0; i < 7; i++) likeList.push({ userId: `u${i}`, pegCount: 13 + i * 7 });
  const profiles = Object.fromEntries(likeList.map((e) => [e.userId, { pegCount: 0, currentStreak: 0 }]));
  const r = run({ feedResult: 1, likeList, unlikeList: [{ userId: "x", pegCount: 999 }] }, profiles);
  assert.ok(Math.abs(r.paidOut - r.distributablePool) <= likeList.length, `${r.paidOut} vs ${r.distributablePool}`);
});

test("streak multiplier applies from the 3rd consecutive win", () => {
  const toldya = { feedResult: 2, likeList: [{ userId: "l", pegCount: 100 }], unlikeList: [{ userId: "w", pegCount: 100 }] };
  const r = run(toldya, { w: { pegCount: 0, stashCount: 0, currentStreak: 2 }, l: {} });
  // pool 200 -> 190; x1.2 = 228; 70% = 160, stash 68
  assert.equal(r.paidOut, 228);
  assert.equal(r.updates["profile/w/pegCount"], 160);
  assert.equal(r.updates["profile/w/stashCount"], 68);
  assert.equal(r.updates["profile/w/currentStreak"], 3);
});

test("no winners: nobody is paid, losers' streak resets, still marked done", () => {
  const r = run({ feedResult: 1, likeList: [], unlikeList: [{ userId: "c", pegCount: 50 }] }, { c: { currentStreak: 5 } });
  assert.equal(r.paidOut, 0);
  assert.equal(r.updates["profile/c/currentStreak"], 0);
  assert.equal(r.updates["toldya/t1/distributionDone"], true);
});

test("duplicate entries for one winner are merged, not overwritten", () => {
  const toldya = {
    feedResult: 1,
    likeList: [{ userId: "a", pegCount: 100 }, { userId: "a", pegCount: 100 }, { userId: "b", pegCount: 200 }],
    unlikeList: [],
  };
  const r = run(toldya, { a: { pegCount: 0, currentStreak: 0 }, b: { pegCount: 0, currentStreak: 0 } });
  assert.equal(r.updates["profile/a/pegCount"], r.updates["profile/b/pegCount"]);
});

test("missing winner profile is skipped without failing", () => {
  const r = run({ feedResult: 1, likeList: [{ userId: "gone", pegCount: 10 }], unlikeList: [] }, {});
  assert.equal(r.updates["profile/gone/pegCount"], undefined);
  assert.equal(r.paidOut, 0);
});

test("legacy string entries in the losing list still reset streaks", () => {
  const r = run({ feedResult: 1, likeList: [], unlikeList: ["old-user"] }, {});
  assert.equal(r.updates["profile/old-user/currentStreak"], 0);
});

test("involvedUserIds covers both sides and the creator", () => {
  const ids = involvedUserIds({ userId: "c", likeList: [{ userId: "a" }], unlikeList: [{ userId: "b" }, "a"] });
  assert.deepEqual(ids.sort(), ["a", "b", "c"]);
});

test("default output uses RTDB server increments for balances and scores", () => {
  const r = computeDistribution({
    key: "t1",
    nowIso: NOW,
    toldya: { userId: "c", feedResult: 1, likeList: [{ userId: "a", pegCount: 10 }], unlikeList: [] },
    profiles: { a: {}, c: {} },
  });
  assert.deepEqual(r.updates["profile/a/pegCount"], { ".sv": { increment: 7 } });
  assert.deepEqual(r.updates["profile/c/predictorScore"], { ".sv": { increment: 1 } });
  assert.equal(r.updates["profile/a/currentStreak"], 1);
});
