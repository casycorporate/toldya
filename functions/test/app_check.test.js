const test = require("node:test");
const assert = require("node:assert");

function load(envValue) {
  delete require.cache[require.resolve("../app_check")];
  if (envValue === undefined) delete process.env.APP_CHECK_ENFORCE;
  else process.env.APP_CHECK_ENFORCE = envValue;
  const m = require("../app_check");
  delete process.env.APP_CHECK_ENFORCE;
  return m;
}

test("App Check varsayılan olarak zorunlu değil", () => {
  const m = load(undefined);
  assert.strictEqual(m.isEnforced("submitStake"), false);
  assert.deepStrictEqual(m.callableRunOptions("submitStake"), { enforceAppCheck: false });
});

test("APP_CHECK_ENFORCE=true ile hepsi zorunlu; diğer seçenekler korunur", () => {
  const m = load("true");
  assert.deepStrictEqual(m.callableRunOptions("x", { timeoutSeconds: 300, enforceAppCheck: false }), {
    timeoutSeconds: 300,
    enforceAppCheck: true,
  });
});

test("true,-submitStake: submitStake hariç hepsi zorunlu (Aşama 1)", () => {
  const m = load(" true , -submitStake ");
  assert.strictEqual(m.isEnforced("submitStake"), false);
  assert.strictEqual(m.isEnforced("claimDailyBonus"), true);
  assert.strictEqual(m.isEnforced("adminRunAiResolution"), true);
});

test("ad listesi: yalnızca listedekiler zorunlu", () => {
  const m = load("claimDailyBonus,disputeToldya");
  assert.strictEqual(m.isEnforced("claimDailyBonus"), true);
  assert.strictEqual(m.isEnforced("disputeToldya"), true);
  assert.strictEqual(m.isEnforced("submitStake"), false);
});

test("false veya anlamsız değer zorunlu yapmaz", () => {
  for (const v of ["false", "", "0"]) {
    assert.strictEqual(load(v).isEnforced("submitStake"), false, v);
  }
});

test("callableRunOptions adsız çağrılırsa hata verir", () => {
  const m = load(undefined);
  assert.throws(() => m.callableRunOptions());
});

test("withAppCheckLog işleyiciyi aynı argümanlarla çağırır", async () => {
  const m = load(undefined);
  const wrapped = m.withAppCheckLog("x", async (data, context) => ({ data, uid: context.auth.uid }));
  const res = await wrapped({ a: 1 }, { auth: { uid: "u" }, app: { appId: "app" } });
  assert.deepStrictEqual(res, { data: { a: 1 }, uid: "u" });
});
