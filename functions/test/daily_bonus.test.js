const test = require("node:test");
const assert = require("node:assert/strict");
const { bonusDayKey, canClaimDailyBonus, applyDailyBonus } = require("../daily_bonus");

test("bonusDayKey: Türkiye saatine göre gün", () => {
  // 20 Aralık 21:30 UTC = 21 Aralık 00:30 Türkiye
  assert.equal(bonusDayKey(new Date("2026-12-20T21:30:00Z")), "2026-12-21");
  assert.equal(bonusDayKey(new Date("2026-12-20T20:59:59Z")), "2026-12-20");
  assert.equal(bonusDayKey("geçersiz"), null);
});

test("canClaimDailyBonus: Türkiye'de gece yarısından sonra yeniden alınabilir", () => {
  const last = "2026-12-20T10:00:00.000Z"; // 13:00 Türkiye
  assert.equal(canClaimDailyBonus(last, new Date("2026-12-20T20:00:00Z")), false); // 23:00 TR
  assert.equal(canClaimDailyBonus(last, new Date("2026-12-20T21:00:00Z")), true); // 00:00 TR
  assert.equal(canClaimDailyBonus(null, new Date()), true);
  assert.equal(canClaimDailyBonus("bozuk", new Date()), true);
});

test("applyDailyBonus: bakiyeye ekler ve zamanı yazar", () => {
  const now = new Date("2026-12-21T09:00:00Z");
  const outcome = {};
  const out = applyDailyBonus({ pegCount: 100, userName: "a", lastDailyClaimAt: "2026-12-20T09:00:00Z" }, now, 500, outcome);
  assert.deepEqual(out, { pegCount: 600, userName: "a", lastDailyClaimAt: now.toISOString() });
  assert.equal(outcome.status, "ok");
  assert.equal(outcome.newBalance, 600);
});

test("applyDailyBonus: aynı gün ikinci alım iptal edilir", () => {
  const outcome = {};
  const out = applyDailyBonus({ pegCount: 600, lastDailyClaimAt: "2026-12-21T09:00:00Z" }, new Date("2026-12-21T15:00:00Z"), 500, outcome);
  assert.equal(out, undefined);
  assert.equal(outcome.status, "already_claimed");
});

test("applyDailyBonus: profil yoksa null döner (yeniden deneme için)", () => {
  const outcome = {};
  assert.equal(applyDailyBonus(null, new Date(), 500, outcome), null);
  assert.equal(outcome.status, "not_found");
});

test("applyDailyBonus: pegCount yoksa 0'dan başlar", () => {
  const outcome = {};
  const out = applyDailyBonus({}, new Date("2026-12-21T09:00:00Z"), 500, outcome);
  assert.equal(out.pegCount, 500);
});
