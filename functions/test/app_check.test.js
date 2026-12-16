const test = require("node:test");
const assert = require("node:assert");

function load(envValue) {
  delete require.cache[require.resolve("../app_check")];
  if (envValue === undefined) delete process.env.APP_CHECK_ENFORCE;
  else process.env.APP_CHECK_ENFORCE = envValue;
  return require("../app_check");
}

test("App Check varsayılan olarak zorunlu değil", () => {
  const m = load(undefined);
  assert.strictEqual(m.ENFORCE_APP_CHECK, false);
  assert.deepStrictEqual(m.callableRunOptions(), { enforceAppCheck: false });
});

test("APP_CHECK_ENFORCE=true ile zorunlu; diğer seçenekler korunur", () => {
  const m = load("true");
  assert.deepStrictEqual(m.callableRunOptions({ timeoutSeconds: 300, enforceAppCheck: false }), {
    timeoutSeconds: 300,
    enforceAppCheck: true,
  });
  load(undefined);
});

test("withAppCheckLog işleyiciyi aynı argümanlarla çağırır", async () => {
  const m = load(undefined);
  const wrapped = m.withAppCheckLog("x", async (data, context) => ({ data, uid: context.auth.uid }));
  const res = await wrapped({ a: 1 }, { auth: { uid: "u" }, app: { appId: "app" } });
  assert.deepStrictEqual(res, { data: { a: 1 }, uid: "u" });
});
