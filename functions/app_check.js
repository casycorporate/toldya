const log = require("./logger");

/**
 * K5 — Callable'larda App Check zorunluluğu.
 *
 * `functions/.env` içindeki `APP_CHECK_ENFORCE` deploy sırasında okunur:
 *   - boş / yok       → hiçbir callable zorunlu değil (varsayılan)
 *   - `true`          → tüm callable'lar zorunlu
 *   - `a,b,c`         → yalnızca adı listede olan callable'lar zorunlu
 *   - `true,-a,-b`    → `a` ve `b` hariç hepsi zorunlu
 *
 * Kademeli geçiş (ayrıntı: docs/APP_CHECK.md):
 *   Aşama 1: `APP_CHECK_ENFORCE=true,-submitStake`. Mağazadaki 1.0.0 sürümü diğer callable'ları
 *            `httpsCallable` ile çağırır ve SDK App Check token'ını kendisi ekler; yalnızca
 *            `submitStake` ham HTTP ile token'sız gider.
 *   Aşama 2: 1.1.0 yayılıp Remote Config `appVersion=1.1.0` ile eski sürüm kapatılınca
 *            `APP_CHECK_ENFORCE=true`.
 *
 * Debug derlemeler (debug provider) için Firebase Console > App Check > Debug tokens
 * altında token kaydı gerekir.
 */
function parseEnforce(raw) {
  const parts = String(raw || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  const all = parts.includes("true");
  const include = new Set(parts.filter((p) => p !== "true" && !p.startsWith("-")));
  const exclude = new Set(parts.filter((p) => p.startsWith("-")).map((p) => p.slice(1)));
  return (name) => {
    if (exclude.has(name)) return false;
    return all || include.has(name);
  };
}

const isEnforced = parseEnforce(process.env.APP_CHECK_ENFORCE);

/** `functions.runWith(...)` seçenekleri; App Check ayarını tek yerden verir. */
function callableRunOptions(name, extra = {}) {
  if (typeof name !== "string" || !name) {
    throw new Error("callableRunOptions: callable adı gerekli");
  }
  return { ...extra, enforceAppCheck: isEnforced(name) };
}

/**
 * Her çağrıda App Check doğrulamasının sonucunu loglar; zorunluluğu açmadan önce
 * Cloud Logging'de `appcheck` araması ile doğrulanmamış çağrı oranı izlenir.
 */
function withAppCheckLog(name, handler) {
  const enforced = isEnforced(name);
  return (data, context) => {
    log.info("appcheck", { fn: name, verified: Boolean(context && context.app), enforced });
    return handler(data, context);
  };
}

module.exports = { parseEnforce, isEnforced, callableRunOptions, withAppCheckLog };
