/**
 * AI sonuçlandırma işi: adayları bulur, ajanı çağırır, kararı yazar, auto modda sonucu girer.
 * Bağımlılıklar (db, askAgent, saat) parametreyle verilebilir; test/ai_resolution_job.test.js
 * sahte RTDB ile çalıştırır.
 */

const ai = require("./ai_resolver");
const log = require("./logger");

const SETTINGS_PATH = "settings/aiResolver";

async function loadConfig(db) {
  try {
    const snap = await db.ref(SETTINGS_PATH).once("value");
    return ai.normalizeConfig(snap.val());
  } catch (e) {
    log.warn("[aiResolution] settings read failed, using defaults", { message: e?.message });
    return ai.normalizeConfig(null);
  }
}

/** Aynı tahmine iki çalışmanın aynı anda girmesini önler. Başarılıysa yeni deneme sayısını döner. */
async function claim(db, key, nowMs, config, force) {
  let attempts = null;
  const tx = await db.ref(`toldya/${key}/aiResolution`).transaction((cur) => {
    const c = cur || {};
    if (c.status === ai.STATUS_RUNNING) {
      const t = Date.parse(c.claimedAt || "");
      if (Number.isFinite(t) && nowMs - t < ai.RUNNING_STALE_MS) return undefined;
    }
    const prev = Number(c.attempts) || 0;
    if (!force && prev >= config.maxAttempts) return undefined;
    attempts = prev + 1;
    return { ...c, status: ai.STATUS_RUNNING, claimedAt: new Date(nowMs).toISOString(), attempts };
  });
  return tx.committed ? attempts : null;
}

/**
 * Sonucu ajan adına yazar; yalnızca tahmin hâlâ sonuç bekliyorsa (feedResult boş, statu 5|1).
 * Transaction tüm düğümde: admin bu arada sonucu girdiyse ya da tahmin süre aşımıyla iptal edildiyse
 * (auto_cancel.js, statu 8) hiçbir şey yazılmaz.
 */
async function applyAutoResolve(db, key, fields) {
  let applied = false;
  const tx = await db.ref(`toldya/${key}`).transaction((cur) => {
    applied = false;
    // Admin SDK ilk denemeyi önbelleksiz (null) çalıştırabilir; null dönmek sunucu değeriyle yeniden dener.
    if (cur === null) return null;
    const statu = Number(cur.statu);
    if (cur.feedResult != null || (statu !== 5 && statu !== 1)) return undefined;
    applied = true;
    return { ...cur, ...fields };
  });
  return !!(tx.committed && applied);
}

async function processOne({ db, key, toldya, config, askAgent, nowMs, force, like, unlike, statuOk }) {
  const attempts = await claim(db, key, nowMs, config, force);
  if (attempts == null) return { key, skipped: "claimed_elsewhere" };

  const aiRef = db.ref(`toldya/${key}/aiResolution`);
  let result;
  try {
    result = await askAgent({ toldya, nowIso: new Date(nowMs).toISOString() });
  } catch (e) {
    log.error("[aiResolution] agent failed", { key, message: e?.message });
    await aiRef.update({
      status: ai.STATUS_ERROR,
      error: String(e?.message || e).slice(0, 300),
      lastAttemptAt: new Date(nowMs).toISOString(),
    });
    return { key, error: true };
  }

  const v = ai.parseVerdict(result.toolInput, result.seenUrls);
  let action = ai.decideAction(v, config);
  const record = ai.buildAiRecord({ v, action, model: result.model, nowMs, attempts, mode: config.mode, usage: result.usage });
  record.stopReason = result.stopReason || null;

  if (action === ai.ACTION_AUTO_RESOLVE) {
    const fields = ai.buildAutoResolveFields({ v, model: result.model, nowMs, like, unlike, statuOk });
    const applied = await applyAutoResolve(db, key, fields);
    if (!applied) {
      action = ai.ACTION_SUGGEST;
      record.action = action;
      record.note = "admin_resolved_first";
    }
  }
  await aiRef.set(record);
  log.info("[aiResolution] verdict", { key, verdict: v.verdict, confidence: v.confidence, action, sourceSeen: v.sourceSeen });
  return { key, verdict: v.verdict, confidence: v.confidence, action };
}

/**
 * Zamanlanmış çalışma ya da admin isteği. onlyKey verilirse yalnız o tahmin işlenir (force).
 * Dönen özet loglanır / callable'dan döner.
 */
/** Bu süreden sonra yeni tahmine başlanmaz (fonksiyon 540 sn'de kesilir). */
const START_BUDGET_MS = 5 * 60 * 1000;

async function runAiResolutionLogic({ db, askAgent, nowMs = Date.now(), onlyKey = null, constants, clock = Date.now }) {
  const startedAt = clock();
  const { FEED_RESULT_LIKE: like, FEED_RESULT_UNLIKE: unlike, STATU_OK: statuOk } = constants;
  const config = await loadConfig(db);
  if (!onlyKey && (config.mode === ai.MODE_OFF || config.maxPerRun === 0)) {
    return { mode: config.mode, processed: 0, results: [] };
  }

  let candidates = [];
  if (onlyKey) {
    const snap = await db.ref(`toldya/${onlyKey}`).once("value");
    const t = snap.val();
    const why = ai.skipReason(t, nowMs, config, { force: true });
    if (why) return { mode: config.mode, processed: 0, results: [{ key: onlyKey, skipped: why }] };
    candidates = [[onlyKey, t]];
  } else {
    const snap = await db.ref("toldya").once("value");
    const all = snap.val() || {};
    candidates = Object.entries(all)
      .filter(([, t]) => ai.skipReason(t, nowMs, config) == null)
      // Bitişi en eski olan önce.
      .sort((a, b) => Date.parse(a[1].endDate) - Date.parse(b[1].endDate))
      .slice(0, config.maxPerRun);
  }

  const results = [];
  // Sırayla: maliyeti ve hız sınırını öngörülebilir tutar.
  for (const [key, toldya] of candidates) {
    if (clock() - startedAt > START_BUDGET_MS) {
      results.push({ key, skipped: "time_budget" });
      continue;
    }
    results.push(await processOne({ db, key, toldya, config, askAgent, nowMs, force: !!onlyKey, like, unlike, statuOk }));
  }
  return { mode: config.mode, processed: results.filter((r) => !r.skipped).length, results };
}

module.exports = { SETTINGS_PATH, loadConfig, runAiResolutionLogic };
