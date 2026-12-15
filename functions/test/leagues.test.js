const test = require("node:test");
const assert = require("node:assert/strict");
const {
  computeNextTiers,
  getTierFromXp,
  getISOWeekId,
  getWeekEndISO,
  getNextWeekId,
} = require("../leagues");

const reg = (extra = {}) => ({ createdAt: "2026-01-01", ...extra });

test("getTierFromXp boundaries", () => {
  assert.equal(getTierFromXp(0), "Bronze");
  assert.equal(getTierFromXp(500), "Bronze");
  assert.equal(getTierFromXp(501), "Silver");
  assert.equal(getTierFromXp(1500), "Silver");
  assert.equal(getTierFromXp(3500), "Gold");
  assert.equal(getTierFromXp(3501), "Diamond");
  assert.equal(getTierFromXp("700"), "Silver");
  assert.equal(getTierFromXp(undefined), "Bronze");
});

test("ISO week ids around year boundaries", () => {
  assert.equal(getISOWeekId(new Date("2026-12-15T12:00:00Z")), "2026-W51");
  assert.equal(getISOWeekId(new Date("2027-01-01T12:00:00Z")), "2026-W53");
  assert.equal(getISOWeekId(new Date("2025-12-29T12:00:00Z")), "2026-W01");
  assert.equal(getNextWeekId(new Date("2026-12-27T23:59:00Z")), "2026-W53");
});

test("week end is Sunday 23:59 UTC", () => {
  assert.equal(getWeekEndISO("2026-W51"), "2026-12-20T23:59:00.000Z");
  assert.equal(getWeekEndISO("2026-W01"), "2026-01-04T23:59:00.000Z");
  assert.equal(getWeekEndISO("bad"), null);
});

test("top 5 promote, rank 26+ demote, the rest stay", () => {
  const group = {};
  const profiles = {};
  for (let i = 0; i < 30; i++) {
    const uid = `u${String(i).padStart(2, "0")}`;
    group[uid] = 1000 - i; // u00 best
    profiles[uid] = reg({ tier: "Silver" });
  }
  const next = computeNextTiers({ g0: group }, profiles);
  assert.equal(next.u00, "Gold");
  assert.equal(next.u04, "Gold");
  assert.equal(next.u05, "Silver");
  assert.equal(next.u24, "Silver");
  assert.equal(next.u25, "Bronze");
  assert.equal(next.u29, "Bronze");
});

test("tiers are clamped at Diamond and Bronze", () => {
  const group = {};
  const profiles = {};
  for (let i = 0; i < 30; i++) {
    group[`d${i}`] = 100 - i;
    profiles[`d${i}`] = reg({ tier: i < 5 ? "Diamond" : "Bronze" });
  }
  const next = computeNextTiers({ g: group }, profiles);
  assert.equal(next.d0, "Diamond");
  assert.equal(next.d29, "Bronze");
});

test("unregistered ghost nodes are ignored; users outside groups get tier from xp", () => {
  const next = computeNextTiers(
    { g: { ghost: 999, a: 10 } },
    { ghost: { leagueGroupId: "0" }, a: reg({ tier: "Gold" }), newcomer: reg({ xp: 2000 }) }
  );
  assert.equal(next.ghost, undefined);
  assert.equal(next.a, "Diamond"); // tek kişilik grupta 1. → yükselir
  assert.equal(next.newcomer, "Gold");
});

test("empty input", () => {
  assert.deepEqual(computeNextTiers(null, {}), {});
});
