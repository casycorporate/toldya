const test = require("node:test");
const assert = require("node:assert/strict");
const { xpUpdates, xpUpdatesForAwards, XP_RULES } = require("../xp");
const { computeDistribution } = require("../payout");

const inc = (n) => ({ inc: n });

test("XP goes to total, weekly and the current league group", () => {
  const u = xpUpdates({
    userId: "a",
    profile: { leagueWeekId: "2026-W51", leagueGroupId: "Gold_0" },
    amount: 10,
    currentWeekId: "2026-W51",
    increment: inc,
  });
  assert.deepEqual(u, {
    "profile/a/xp": { inc: 10 },
    "profile/a/weeklyXp": { inc: 10 },
    "leagues/weeks/2026-W51/groups/Gold_0/a": { inc: 10 },
  });
});

test("no group write when the user's group is from an older week or missing", () => {
  const old = xpUpdates({ userId: "a", profile: { leagueWeekId: "2026-W50", leagueGroupId: "0" }, amount: 5, currentWeekId: "2026-W51", increment: inc });
  assert.equal(Object.keys(old).length, 2);
  const none = xpUpdates({ userId: "a", profile: undefined, amount: 5, currentWeekId: "2026-W51", increment: inc });
  assert.equal(Object.keys(none).length, 2);
  assert.deepEqual(xpUpdates({ userId: "a", profile: {}, amount: 0, currentWeekId: null, increment: inc }), {});
});

test("distribution awards XP to winners and the creator", () => {
  const r = computeDistribution({
    key: "t",
    nowIso: "x",
    toldya: { userId: "c", feedResult: 1, likeList: [{ userId: "w", pegCount: 10 }, { userId: "c", pegCount: 10 }], unlikeList: [{ userId: "l", pegCount: 10 }] },
    profiles: { w: {}, c: {}, l: {} },
    config: { XP_CORRECT_PREDICTION: XP_RULES.CORRECT_PREDICTION, XP_CREATOR_RESOLVED: XP_RULES.CREATOR_RESOLVED },
  });
  assert.deepEqual(r.xpAwards, { w: 25, c: 30 });
  const u = xpUpdatesForAwards({ awards: r.xpAwards, profiles: {}, currentWeekId: null, increment: inc });
  assert.deepEqual(u["profile/c/xp"], { inc: 30 });
  assert.equal(u["profile/l/xp"], undefined);
});
