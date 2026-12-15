/**
 * Şeffaf sonuçlandırma ve itiraz penceresi (U2).
 *
 * Akış:
 *  1. Admin sonucu girerken gerekçe (resolutionNote) ve isteğe bağlı kaynak linki verir;
 *     disputeWindowEndsAt = resolvedAt + DISPUTE_WINDOW_MS yazılır.
 *  2. Pencere açıkken o tahmine katılmış kullanıcılar (sahibi hariç) bir kez, gerekçeyle itiraz eder.
 *  3. İtiraz sayısı eşiğe ulaşırsa disputeStatus = "review": dağıtım durur, admin sonucu
 *     onaylar ("upheld") ya da tersine çevirir ("overturned").
 *  4. Pencere kapanınca ve inceleme yoksa dağıtım her zamanki gibi yapılır.
 *
 * Bu dosya Firebase'e dokunmaz; callables.js ve tokenomics.js kullanır, test/disputes.test.js test eder.
 */

const DISPUTE_WINDOW_MS = 24 * 60 * 60 * 1000;
const DISPUTE_MIN_COUNT = 3;
const DISPUTE_MIN_RATIO = 0.2;
const NOTE_MIN = 10;
const NOTE_MAX = 500;
const REASON_MIN = 5;
const REASON_MAX = 300;

const DISPUTE_STATUS_REVIEW = "review";
const DISPUTE_STATUS_UPHELD = "upheld";
const DISPUTE_STATUS_OVERTURNED = "overturned";

function participantIds(toldya) {
  const ids = new Set();
  for (const el of [...(toldya.likeList || []), ...(toldya.unlikeList || [])]) {
    const raw = el && typeof el === "object" ? el.userId : el;
    const uid = raw != null ? String(raw).trim() : "";
    if (uid) ids.add(uid);
  }
  return ids;
}

/** İncelemeyi başlatan itiraz sayısı: en az 3 ya da katılımcıların %20'si; katılımcı sayısını aşamaz. */
function disputeThreshold(participantCount) {
  const n = Math.max(1, participantCount);
  return Math.min(Math.max(DISPUTE_MIN_COUNT, Math.ceil(DISPUTE_MIN_RATIO * n)), n);
}

/** https/http dışını ve aşırı uzun linkleri reddeder; boş ise null döner. */
function normalizeSourceUrl(raw) {
  if (raw == null) return null;
  const s = String(raw).trim();
  if (!s) return null;
  if (s.length > 500) throw new Error("source_too_long");
  let u;
  try {
    u = new URL(s);
  } catch (_) {
    throw new Error("source_invalid");
  }
  if (u.protocol !== "https:" && u.protocol !== "http:") throw new Error("source_invalid");
  return u.toString();
}

function normalizeText(raw, min, max, code) {
  const s = raw == null ? "" : String(raw).trim().replace(/\s+/g, " ");
  if (s.length < min) throw new Error(`${code}_too_short`);
  if (s.length > max) throw new Error(`${code}_too_long`);
  return s;
}

/** adminResolveToldya için ek alanlar. */
function resolutionFields({ note, sourceUrl, nowMs }) {
  return {
    resolutionNote: normalizeText(note, NOTE_MIN, NOTE_MAX, "note"),
    resolutionSourceUrl: normalizeSourceUrl(sourceUrl),
    disputeWindowEndsAt: new Date(nowMs + DISPUTE_WINDOW_MS).toISOString(),
    disputeCount: 0,
  };
}

/**
 * Dağıtım itiraz süreci yüzünden beklemeli mi? Beklemeliyse sebep kodu döner.
 * disputeWindowEndsAt olmayan eski kayıtlar beklemez (geriye uyum).
 */
function disputeHoldReason(toldya, nowMs) {
  if (toldya.disputeStatus === DISPUTE_STATUS_REVIEW) return "under_review";
  if (toldya.disputeWindowEndsAt) {
    const end = Date.parse(toldya.disputeWindowEndsAt);
    if (Number.isFinite(end) && nowMs < end) return "dispute_window_open";
  }
  return null;
}

/**
 * Kullanıcının itirazını doğrular ve yazılacak güncellemeleri üretir.
 * Hata durumunda Error(code) fırlatır: not_resolved, already_distributed, window_closed,
 * under_review, not_participant, is_owner, already_disputed, reason_too_short/long.
 */
function buildDispute({ key, toldya, userId, reason, nowMs, statuOk }) {
  if (toldya.statu !== statuOk || toldya.feedResult == null) throw new Error("not_resolved");
  if (toldya.distributionDone) throw new Error("already_distributed");
  if (toldya.disputeStatus && toldya.disputeStatus !== DISPUTE_STATUS_REVIEW) throw new Error("window_closed");
  const end = Date.parse(toldya.disputeWindowEndsAt || "");
  if (!Number.isFinite(end) || nowMs >= end) throw new Error("window_closed");
  const participants = participantIds(toldya);
  if (String(toldya.userId || "").trim() === userId) throw new Error("is_owner");
  if (!participants.has(userId)) throw new Error("not_participant");
  const disputes = toldya.disputes || {};
  if (disputes[userId]) throw new Error("already_disputed");
  const cleanReason = normalizeText(reason, REASON_MIN, REASON_MAX, "reason");

  const newCount = Object.keys(disputes).length + 1;
  const threshold = disputeThreshold(participants.size);
  const updates = {
    [`toldya/${key}/disputes/${userId}`]: { reason: cleanReason, createdAt: new Date(nowMs).toISOString() },
    [`toldya/${key}/disputeCount`]: newCount,
  };
  const triggersReview = newCount >= threshold && toldya.disputeStatus !== DISPUTE_STATUS_REVIEW;
  if (triggersReview) {
    updates[`toldya/${key}/disputeStatus`] = DISPUTE_STATUS_REVIEW;
    updates[`toldya/${key}/disputeReviewStartedAt`] = new Date(nowMs).toISOString();
  }
  return { updates, disputeCount: newCount, threshold, triggersReview };
}

/**
 * Admin incelemesi sonucu. overturn: feedResult ters çevrilir. Her iki durumda pencere kapanır
 * (disputeWindowEndsAt = şimdi) ve dağıtım bir sonraki çalışmada yapılır.
 */
function buildReviewDecision({ key, toldya, decision, note, adminId, nowMs, like, unlike }) {
  if (toldya.distributionDone) throw new Error("already_distributed");
  if (toldya.disputeStatus !== DISPUTE_STATUS_REVIEW) throw new Error("not_under_review");
  if (decision !== "uphold" && decision !== "overturn") throw new Error("invalid_decision");
  const nowIso = new Date(nowMs).toISOString();
  const updates = {
    [`toldya/${key}/disputeStatus`]: decision === "uphold" ? DISPUTE_STATUS_UPHELD : DISPUTE_STATUS_OVERTURNED,
    [`toldya/${key}/disputeReviewNote`]: normalizeText(note, NOTE_MIN, NOTE_MAX, "note"),
    [`toldya/${key}/disputeReviewedBy`]: adminId,
    [`toldya/${key}/disputeReviewedAt`]: nowIso,
    [`toldya/${key}/disputeWindowEndsAt`]: nowIso,
  };
  if (decision === "overturn") {
    updates[`toldya/${key}/feedResult`] = toldya.feedResult === like ? unlike : like;
    updates[`toldya/${key}/previousFeedResult`] = toldya.feedResult;
  }
  return updates;
}

module.exports = {
  DISPUTE_WINDOW_MS,
  DISPUTE_MIN_COUNT,
  DISPUTE_MIN_RATIO,
  DISPUTE_STATUS_REVIEW,
  DISPUTE_STATUS_UPHELD,
  DISPUTE_STATUS_OVERTURNED,
  participantIds,
  disputeThreshold,
  normalizeSourceUrl,
  resolutionFields,
  disputeHoldReason,
  buildDispute,
  buildReviewDecision,
};
