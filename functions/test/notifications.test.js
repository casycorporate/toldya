const test = require("node:test");
const assert = require("node:assert/strict");
const { pickFcmTarget } = require("../notifications");

test("FID varsa token yerine FID hedeflenir", () => {
  assert.deepEqual(pickFcmTarget({ fcmFid: " fid-1 ", fcmToken: "tok-1" }), { fid: "fid-1" });
});

test("FID yoksa eski sürümün token'ına geri düşülür", () => {
  assert.deepEqual(pickFcmTarget({ fcmToken: "tok-1" }), { token: "tok-1" });
  assert.deepEqual(pickFcmTarget({ fcmFid: "  ", fcmToken: "tok-1" }), { token: "tok-1" });
});

test("Kayıt yoksa hedef yok", () => {
  assert.equal(pickFcmTarget(null), null);
  assert.equal(pickFcmTarget({}), null);
  assert.equal(pickFcmTarget({ fcmToken: "" }), null);
});
