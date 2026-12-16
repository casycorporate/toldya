const log = require("./logger");

/**
 * K5 — Callable'larda App Check zorunluluğu.
 *
 * Varsayılan KAPALI. Açmak için `functions/.env` dosyasına `APP_CHECK_ENFORCE=true`
 * yazıp fonksiyonları yeniden deploy edin (değer deploy sırasında okunur).
 *
 * Neden varsayılan kapalı: mağazadaki eski sürüm (1.0.0+8) `submitStake`'i ham HTTP ile
 * App Check başlığı olmadan çağırıyor; zorunluluk açılırsa o kullanıcıların katılımları
 * reddedilir. Yeni sürüm yayılıp `appcheck` loglarında `verified:false` oranı düşünce açın.
 * Debug derlemeler (debug provider) için Firebase Console > App Check > Debug tokens
 * altında token kaydı gerekir.
 */
const ENFORCE_APP_CHECK = process.env.APP_CHECK_ENFORCE === "true";

/** `functions.runWith(...)` seçenekleri; App Check ayarını tek yerden verir. */
function callableRunOptions(extra = {}) {
  return { ...extra, enforceAppCheck: ENFORCE_APP_CHECK };
}

/**
 * Her çağrıda App Check doğrulamasının sonucunu loglar; zorunluluğu açmadan önce
 * Cloud Logging'de `appcheck` araması ile doğrulanmamış çağrı oranı izlenir.
 */
function withAppCheckLog(name, handler) {
  return (data, context) => {
    log.info("appcheck", { fn: name, verified: Boolean(context && context.app), enforced: ENFORCE_APP_CHECK });
    return handler(data, context);
  };
}

module.exports = { ENFORCE_APP_CHECK, callableRunOptions, withAppCheckLog };
