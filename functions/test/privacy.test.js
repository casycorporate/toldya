const test = require("node:test");
const assert = require("node:assert/strict");
const { toUidList, acceptedReporters, normalizeReason } = require("../privacy_shared");
const { profileUpdates, toldyaUpdates } = require("../migrate_privacy");
const { pickFcmTarget } = require("../notifications");

test("toUidList: dizi ve RTDB nesne biçimi, boş/tekrarlı/geçersiz değerler elenir", () => {
  assert.deepEqual(toUidList(["a", "b", "a", "", null]), ["a", "b"]);
  assert.deepEqual(toUidList({ 0: "a", 2: "c" }), ["a", "c"]);
  assert.deepEqual(toUidList(["x/y", "ok"]), ["ok"]);
  assert.deepEqual(toUidList(null), []);
});

test("acceptedReporters: yalnızca yazan kullanıcının kendi şikâyeti alınır", () => {
  const ctx = { auth: { uid: "alice" }, authType: "USER" };
  assert.deepEqual(acceptedReporters(["bob", "alice"], ctx), ["alice"]);
  assert.deepEqual(acceptedReporters(["bob"], ctx), []);
  assert.deepEqual(acceptedReporters(["bob"], { authType: "ADMIN" }), []);
  assert.deepEqual(acceptedReporters(["bob"], {}), ["bob"]);
});

test("normalizeReason: boş neden 'unspecified', uzun neden kırpılır", () => {
  assert.equal(normalizeReason(""), "unspecified");
  assert.equal(normalizeReason(null), "unspecified");
  assert.equal(normalizeReason("spam"), "spam");
  assert.equal(normalizeReason("x".repeat(100)).length, 64);
});

test("profileUpdates: kişisel alanlar taşınır, var olan özel değer korunur", () => {
  const u = profileUpdates(
    "u1",
    { displayName: "Ali", email: "a@b.c", fcmToken: "tok", dob: "", contact: null },
    { fcmToken: "newer" },
  );
  assert.deepEqual(u, {
    "profilePrivate/u1/email": "a@b.c",
    "profile/u1/email": null,
    "profile/u1/fcmToken": null,
    "profile/u1/dob": null,
  });
  assert.deepEqual(profileUpdates("u2", { displayName: "x" }, null), {});
});

test("toldyaUpdates: şikâyetler taşınır, favoriler yalnızca --favorites ile", () => {
  const now = "2026-12-16T00:00:00.000Z";
  const t = { reportList: ["a", "b"], reportReasons: { b: "spam" }, favList: ["c"] };
  const p1 = toldyaUpdates("p1", t, { a: { reason: "old" } }, { favorites: false, now });
  assert.deepEqual(p1, {
    "toldyaReports/p1/b": { reason: "spam", createdAt: now },
    "toldya/p1/reportList": null,
    "toldya/p1/reportReasons": null,
  });
  const p2 = toldyaUpdates("p1", t, null, { favorites: true, now });
  assert.equal(p2["toldyaReports/p1/a"].reason, "unspecified");
  assert.equal(p2["userFavorites/c/p1"], true);
  assert.equal(p2["toldya/p1/favList"], null);
});

test("pickFcmTarget profilePrivate biçimiyle çalışır", () => {
  assert.deepEqual(pickFcmTarget({ email: "a@b.c", fcmFid: "f" }), { fid: "f" });
});
