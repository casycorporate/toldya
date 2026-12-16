/**
 * Profil gizliliği migrasyonu (docs/PROFIL_GIZLILIGI.md). Yerel Node ile çalışır,
 * Cloud Function değildir. Tekrar çalıştırmak güvenlidir (idempotent).
 *
 *   cd functions
 *   node migrate_privacy.js                 # kuru çalıştırma: yalnızca sayar
 *   node migrate_privacy.js --apply         # 1. aşama: profil alanları + şikâyetler
 *   node migrate_privacy.js --apply --favorites   # 2. aşama: favori dizileri de
 *
 * Yaptıkları:
 *  - profile/{uid}/{email,contact,dob,fcmFid,fcmToken} → profilePrivate/{uid} (orada
 *    zaten değer varsa korunur), herkese açık kopya silinir.
 *  - toldya/{id}/reportList + reportReasons → toldyaReports/{id}/{uid}, diziler silinir.
 *  - --favorites: toldya/{id}/favList → userFavorites/{uid}/{id}, dizi silinir. Eski
 *    sürümün favoriler sekmesi bu diziyi okuduğu için yalnızca 2. aşamada verilir.
 *
 * Erişim: GOOGLE_APPLICATION_CREDENTIALS veya `gcloud auth application-default login`.
 * Veritabanı: DATABASE_URL, yoksa .firebaserc'teki proje.
 */
const path = require("path");
const fs = require("fs");
const {
  PRIVATE_PROFILE_FIELDS,
  UNSPECIFIED_REASON,
  toUidList,
  normalizeReason,
} = require("./privacy_shared");

const APPLY = process.argv.includes("--apply");
const FAVORITES = process.argv.includes("--favorites");
const BATCH = 400;

/**
 * Tek bir profil düğümü için gereken güncellemeleri hesaplar.
 * @returns {Record<string, unknown>}
 */
function profileUpdates(uid, profile, existingPrivate) {
  const updates = {};
  if (!profile || typeof profile !== "object") return updates;
  const priv = existingPrivate && typeof existingPrivate === "object" ? existingPrivate : {};
  for (const field of PRIVATE_PROFILE_FIELDS) {
    if (profile[field] === undefined || profile[field] === null) continue;
    const empty = typeof profile[field] === "string" && profile[field].trim() === "";
    if (!empty && (priv[field] === undefined || priv[field] === null)) {
      updates[`profilePrivate/${uid}/${field}`] = profile[field];
    }
    updates[`profile/${uid}/${field}`] = null;
  }
  return updates;
}

/**
 * Tek bir tahmin için şikâyet/favori güncellemelerini hesaplar.
 * @returns {Record<string, unknown>}
 */
function toldyaUpdates(toldyaId, toldya, existingReports, { favorites, now }) {
  const updates = {};
  if (!toldya || typeof toldya !== "object") return updates;
  const reports = existingReports && typeof existingReports === "object" ? existingReports : {};

  const reasons = toldya.reportReasons && typeof toldya.reportReasons === "object" ? toldya.reportReasons : {};
  const reporters = new Set([...toUidList(toldya.reportList), ...Object.keys(reasons)]);
  for (const uid of reporters) {
    if (!uid || uid.includes("/") || reports[uid]) continue;
    updates[`toldyaReports/${toldyaId}/${uid}`] = {
      reason: reasons[uid] != null ? normalizeReason(reasons[uid]) : UNSPECIFIED_REASON,
      createdAt: now,
    };
  }
  if (toldya.reportList !== undefined) updates[`toldya/${toldyaId}/reportList`] = null;
  if (toldya.reportReasons !== undefined) updates[`toldya/${toldyaId}/reportReasons`] = null;

  if (favorites && toldya.favList !== undefined) {
    for (const uid of toUidList(toldya.favList)) {
      updates[`userFavorites/${uid}/${toldyaId}`] = true;
    }
    updates[`toldya/${toldyaId}/favList`] = null;
  }
  return updates;
}

async function main() {
  if (!process.env.DATABASE_URL) {
    const rcPath = path.join(__dirname, "..", ".firebaserc");
    let projectId = "casy-570c4";
    if (fs.existsSync(rcPath)) {
      try {
        projectId = JSON.parse(fs.readFileSync(rcPath, "utf8")).projects?.default || projectId;
      } catch (_) {}
    }
    process.env.DATABASE_URL = `https://${projectId}-default-rtdb.firebaseio.com`;
  }
  const { initializeApp, getApps } = require("firebase-admin/app");
  const { getDatabase } = require("firebase-admin/database");
  if (!getApps().length) initializeApp({ databaseURL: process.env.DATABASE_URL });
  const db = getDatabase();

  console.log(`Veritabanı: ${process.env.DATABASE_URL}`);
  console.log(APPLY ? "UYGULANIYOR" : "Kuru çalıştırma (yazmak için --apply)");
  console.log(FAVORITES ? "Favori dizileri de taşınacak (2. aşama)" : "Favori dizilerine dokunulmayacak");

  const [profiles, privates, toldyas, reports] = await Promise.all([
    db.ref("profile").once("value"),
    db.ref("profilePrivate").once("value"),
    db.ref("toldya").once("value"),
    db.ref("toldyaReports").once("value"),
  ]);
  const privMap = privates.val() || {};
  const reportMap = reports.val() || {};
  const now = new Date().toISOString();

  const all = {};
  const stats = { profiles: 0, privateFields: 0, toldyas: 0, reports: 0, favorites: 0 };
  for (const [uid, p] of Object.entries(profiles.val() || {})) {
    const u = profileUpdates(uid, p, privMap[uid]);
    if (Object.keys(u).length) stats.profiles++;
    stats.privateFields += Object.keys(u).filter((k) => k.startsWith("profilePrivate/")).length;
    Object.assign(all, u);
  }
  for (const [id, t] of Object.entries(toldyas.val() || {})) {
    const u = toldyaUpdates(id, t, reportMap[id], { favorites: FAVORITES, now });
    if (Object.keys(u).length) stats.toldyas++;
    stats.reports += Object.keys(u).filter((k) => k.startsWith("toldyaReports/")).length;
    stats.favorites += Object.keys(u).filter((k) => k.startsWith("userFavorites/")).length;
    Object.assign(all, u);
  }

  console.log("Özet:", stats, "toplam yazma:", Object.keys(all).length);
  if (!APPLY) return;

  const keys = Object.keys(all);
  for (let i = 0; i < keys.length; i += BATCH) {
    const chunk = {};
    for (const k of keys.slice(i, i + BATCH)) chunk[k] = all[k];
    await db.ref().update(chunk);
    console.log(`yazıldı ${Math.min(i + BATCH, keys.length)}/${keys.length}`);
  }
  console.log("Bitti.");
}

module.exports = { profileUpdates, toldyaUpdates };

if (require.main === module) {
  main()
    .then(() => process.exit(0))
    .catch((e) => {
      console.error(e);
      process.exit(1);
    });
}
