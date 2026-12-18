/**
 * privacy.js ve migrate_privacy.js'in ortak, saf yardımcıları. Firebase'e bağlanmaz;
 * böylece migrasyon betiği veritabanı adresini ayarlamadan önce yükleyebilir.
 */

/** rules-tests/scripts/build-rules.js PRIVATE_PROFILE_FIELDS ile aynı. */
const PRIVATE_PROFILE_FIELDS = ["email", "contact", "dob", "fcmFid", "fcmToken"];

/** Nedeni bilinmeyen (eski sürümün nedensiz şikâyeti) kayıtlar için. */
const UNSPECIFIED_REASON = "unspecified";

/**
 * Bir RTDB değerini (dizi ya da {0: .., 1: ..} nesnesi) uid listesine çevirir.
 * @param {unknown} value
 * @returns {string[]}
 */
function toUidList(value) {
  if (!value) return [];
  const items = Array.isArray(value) ? value : (typeof value === "object" ? Object.values(value) : []);
  const out = [];
  for (const v of items) {
    const s = v == null ? "" : String(v).trim();
    if (s && s.length <= 128 && !s.includes("/") && !out.includes(s)) out.push(s);
  }
  return out;
}

/**
 * Eski sürümün yazdığı şikâyet listesinden hangi uid'lerin kabul edileceği.
 * Dizinin tamamını herkes yazabildiği için yalnızca yazan kullanıcının kendi
 * kaydı alınır; başkası adına eklenen kayıtlar yok sayılır.
 * @param {string[]} uids
 * @param {{auth?: {uid?: string}, authType?: string}} context
 * @returns {string[]}
 */
function acceptedReporters(uids, context) {
  const authUid = context && context.auth && context.auth.uid;
  if (authUid) return uids.includes(authUid) ? [authUid] : [];
  // Admin SDK yazması (ör. sunucu temizliği) kullanıcı şikâyeti değildir.
  if (context && context.authType === "ADMIN") return [];
  // Kimlik bilgisi gelmediyse (eski çalışma zamanı) olduğu gibi kabul edilir.
  return uids;
}

/**
 * Şikâyet nedenini doğrular (kurallardaki sınırla aynı).
 * @param {unknown} reason
 * @returns {string}
 */
function normalizeReason(reason) {
  const s = reason == null ? "" : String(reason).trim();
  if (!s) return UNSPECIFIED_REASON;
  return s.slice(0, 64);
}

module.exports = {
  PRIVATE_PROFILE_FIELDS,
  UNSPECIFIED_REASON,
  toUidList,
  acceptedReporters,
  normalizeReason,
};
