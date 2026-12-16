/**
 * Sonuçsuz kalan tahminlerin otomatik iptali ve puan iadesi.
 *
 * Bir tahmin bitiş tarihinden sonra kilitlenir (statu 5) ve admin ya da AI ajanı tarafından
 * sonuçlandırılmayı bekler. Kimse sonuç girmezse katılımcıların puanları havuzda süresiz kalırdı.
 * Bu iş, bitişin üzerinden `afterDays` gün geçmiş ve hâlâ sonucu olmayan tahminleri iptal eder
 * (statu 8) ve her katılımcıya yatırdığı puanı geri verir.
 *
 * İki adım, ikisi de tekrar çalıştırılabilir:
 *  1. İptal: toldya/{id} üzerinde transaction. Bu arada admin ya da AI sonucu girdiyse (feedResult
 *     doldu ya da statu değişti) iptal yapılmaz. AI ajanı o an tahmin üzerinde çalışıyorsa beklenir.
 *  2. İade: refundClaimedAt ile sahiplenilir, sonra tek bir çok yollu update ile bütün bakiyeler
 *     (atomik artış) ve refundDone=true birlikte yazılır. Yarıda kalan bir iade (sahiplenip yazamadan
 *     kesilen çalışma) CLAIM_STALE_MS sonra yeniden denenir; refundDone=true olan asla tekrar ödenmez.
 *
 * Ayar: RTDB `settings/autoCancel` = { enabled: true, afterDays: 7 }. Düğüm yoksa varsayılanlar geçerli.
 * Bağımlılıklar (db, saat) parametreyle verilir; test/auto_cancel.test.js sahte RTDB ile çalıştırır.
 */

const log = require("./logger");
const { serverIncrement } = require("./payout");
const { STATUS_RUNNING: AI_STATUS_RUNNING } = require("./ai_resolver");

const SETTINGS_PATH = "settings/autoCancel";
const STATU_CANCELLED = 8;
const CANCEL_REASON_UNRESOLVED = "unresolved_timeout";
const DAY_MS = 24 * 60 * 60 * 1000;

const DEFAULT_CONFIG = Object.freeze({ enabled: true, afterDays: 7 });

/** Sahiplenilmiş ama bitmemiş iade bu süreden sonra yarıda kalmış sayılır (fonksiyon en çok 540 sn sürer). */
const CLAIM_STALE_MS = 15 * 60 * 1000;
/** AI ajanının "çalışıyor" işareti bu süreden eskiyse yarıda kalmış sayılır (ai_resolver ile aynı). */
const AI_RUNNING_STALE_MS = 15 * 60 * 1000;

/** Sonuç bekleyen statüler: 5 kilitli, 1 eski "beklemede" kayıtları (adminResolveToldya da kabul eder). */
const AWAITING_RESULT_STATUS = [5, 1];

function normalizeConfig(raw) {
  const r = raw && typeof raw === "object" ? raw : {};
  const enabled = r.enabled === false || r.enabled === "false" ? false : DEFAULT_CONFIG.enabled;
  const n = Number(r.afterDays);
  // En az 1 gün: AI ajanının denemeleri (3 deneme, 6 saat arayla) bu süreye sığar.
  const afterDays = Number.isFinite(n) ? Math.min(60, Math.max(1, n)) : DEFAULT_CONFIG.afterDays;
  return { enabled, afterDays };
}

function isAiRunning(toldya, nowMs) {
  const ai = toldya.aiResolution;
  if (!ai || ai.status !== AI_STATUS_RUNNING) return false;
  const claimed = Date.parse(ai.claimedAt || "");
  return Number.isFinite(claimed) && nowMs - claimed < AI_RUNNING_STALE_MS;
}

/** Tahmin iptal edilmeli mi? Edilmeyecekse sebep kodu, edilecekse null. */
function cancelSkipReason(toldya, nowMs, config) {
  if (!toldya || typeof toldya !== "object") return "missing";
  if (toldya.parentkey) return "comment";
  if (toldya.feedResult != null) return "already_resolved";
  if (!AWAITING_RESULT_STATUS.includes(Number(toldya.statu))) return "not_awaiting_result";
  const end = Date.parse(toldya.endDate || "");
  if (!Number.isFinite(end)) return "no_end_date";
  if (nowMs < end + config.afterDays * DAY_MS) return "too_early";
  if (isAiRunning(toldya, nowMs)) return "ai_running";
  return null;
}

/** İptal edilmiş ama iadesi bitmemiş tahmin yeniden işlenmeli mi? */
function refundPending(toldya, nowMs) {
  if (!toldya || typeof toldya !== "object") return false;
  if (Number(toldya.statu) !== STATU_CANCELLED) return false;
  if (toldya.refundDone === true) return false;
  const claimed = Date.parse(toldya.refundClaimedAt || "");
  return !Number.isFinite(claimed) || nowMs - claimed >= CLAIM_STALE_MS;
}

function entryUserId(el) {
  if (el == null) return "";
  const raw = typeof el === "object" ? el.userId : el;
  return raw != null ? String(raw).trim() : "";
}

function entryPeg(el) {
  const n = el && typeof el === "object" ? Number(el.pegCount) : 0;
  return Number.isFinite(n) && n > 0 ? Math.floor(n) : 0;
}

function asList(v) {
  if (Array.isArray(v)) return v;
  if (v && typeof v === "object") return Object.values(v);
  return [];
}

/** userId -> iade edilecek puan (iki listede ya da aynı listede birden çok görünse de toplanır). */
function computeRefunds(toldya) {
  const refunds = new Map();
  for (const el of [...asList(toldya.likeList), ...asList(toldya.unlikeList)]) {
    const uid = entryUserId(el);
    const peg = entryPeg(el);
    if (!uid || peg <= 0) continue;
    refunds.set(uid, (refunds.get(uid) || 0) + peg);
  }
  return refunds;
}

/**
 * İade için tek seferde yazılacak çok yollu update.
 * Bakiye artışları atomik: aynı anda yapılan başka bir harcamayı ezmez.
 */
function buildRefundUpdates({ key, toldya, nowIso, increment = serverIncrement }) {
  const refunds = computeRefunds(toldya);
  const updates = {};
  let total = 0;
  for (const [uid, amount] of refunds) {
    updates[`profile/${uid}/pegCount`] = increment(amount);
    total += amount;
  }
  updates[`toldya/${key}/refundDone`] = true;
  updates[`toldya/${key}/refundedAt`] = nowIso;
  updates[`toldya/${key}/refundTotal`] = total;
  updates[`toldya/${key}/refundUserCount`] = refunds.size;
  return { updates, total, users: refunds.size };
}

async function loadConfig(db) {
  try {
    const snap = await db.ref(SETTINGS_PATH).once("value");
    return normalizeConfig(snap.val());
  } catch (e) {
    log.warn("[autoCancel] settings read failed, using defaults", { message: e?.message });
    return normalizeConfig(null);
  }
}

/** Adım 1: tahmini iptal eder. Bu arada sonuç girildiyse ya da başka çalışma iptal ettiyse false. */
async function cancelOne(db, key, nowMs, config) {
  const nowIso = new Date(nowMs).toISOString();
  let cancelled = false;
  const tx = await db.ref(`toldya/${key}`).transaction((cur) => {
    cancelled = false;
    // Admin SDK ilk denemeyi önbelleksiz (null) çalıştırabilir; null dönmek sunucu değeriyle yeniden dener.
    if (cur === null) return null;
    if (cancelSkipReason(cur, nowMs, config) != null) return undefined;
    cancelled = true;
    return {
      ...cur,
      statu: STATU_CANCELLED,
      cancelledAt: nowIso,
      cancelReason: CANCEL_REASON_UNRESOLVED,
      refundDone: false,
      refundClaimedAt: nowIso,
    };
  });
  return !!(tx.committed && cancelled);
}

/** Yarıda kalmış iadeyi yeniden sahiplenir. */
async function reclaimRefund(db, key, nowMs) {
  let claimed = false;
  const tx = await db.ref(`toldya/${key}`).transaction((cur) => {
    claimed = false;
    if (cur === null) return null;
    if (!refundPending(cur, nowMs)) return undefined;
    claimed = true;
    return { ...cur, refundClaimedAt: new Date(nowMs).toISOString() };
  });
  return !!(tx.committed && claimed);
}

/** Adım 2: güncel kaydı okuyup iadeyi tek update ile yazar. */
async function refundOne(db, key, nowMs) {
  const snap = await db.ref(`toldya/${key}`).once("value");
  const toldya = snap.val();
  if (!toldya || toldya.refundDone === true || Number(toldya.statu) !== STATU_CANCELLED) return null;
  const { updates, total, users } = buildRefundUpdates({ key, toldya, nowIso: new Date(nowMs).toISOString() });
  await db.ref().update(updates);
  return { total, users };
}

async function runAutoCancelLogic({ db, nowMs = Date.now() }) {
  const config = await loadConfig(db);
  const snap = await db.ref("toldya").once("value");
  const all = snap.val() || {};

  const results = [];
  for (const [key, toldya] of Object.entries(all)) {
    try {
      if (refundPending(toldya, nowMs)) {
        // Önceki çalışma iptal etti ama iade yazamadan kesildi. Ayar kapalı olsa da tamamlanır.
        if (!(await reclaimRefund(db, key, nowMs))) continue;
        const r = await refundOne(db, key, nowMs);
        if (r) results.push({ key, action: "refund_resumed", ...r });
        continue;
      }
      if (!config.enabled) continue;
      if (cancelSkipReason(toldya, nowMs, config) != null) continue;
      if (!(await cancelOne(db, key, nowMs, config))) continue;
      const r = await refundOne(db, key, nowMs);
      results.push({ key, action: "cancelled", ...(r || {}) });
    } catch (e) {
      log.error("[autoCancel] failed", { key, message: e?.message });
      results.push({ key, error: String(e?.message || e).slice(0, 200) });
    }
  }
  if (results.length) log.info("[autoCancel] done", { results });
  return { enabled: config.enabled, afterDays: config.afterDays, cancelled: results.filter((r) => r.action).length, results };
}

module.exports = {
  SETTINGS_PATH,
  STATU_CANCELLED,
  CANCEL_REASON_UNRESOLVED,
  DEFAULT_CONFIG,
  CLAIM_STALE_MS,
  normalizeConfig,
  cancelSkipReason,
  refundPending,
  computeRefunds,
  buildRefundUpdates,
  runAutoCancelLogic,
};
