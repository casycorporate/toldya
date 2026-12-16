/**
 * Profil gizliliği (docs/PROFIL_GIZLILIGI.md).
 *
 * Kişisel alanlar (e-posta, telefon, doğum tarihi, FCM kaydı) herkese açık
 * `profile/{uid}` yerine yalnızca sahibinin okuyabildiği `profilePrivate/{uid}`
 * altında tutulur. Şikâyetler `toldyaReports/{toldyaId}/{uid}` altında (yalnızca
 * yönetici ve şikâyet eden okur), favoriler `userFavorites/{uid}/{toldyaId}`
 * altındadır.
 *
 * Mağazadaki eski sürüm (1.0.0) bu alanları hâlâ eski yerlerine yazar. Bu dosyadaki
 * tetikleyiciler o yazmaları anında yeni yerlerine taşır ve herkese açık kopyayı
 * siler; böylece eski sürüm kullanılırken de veriler açıkta kalmaz.
 * Favori dizisi (`favList`) eski sürümün favoriler sekmesi için yerinde bırakılır;
 * eski sürüm zorunlu güncellemeye alındıktan sonra migrasyon betiğiyle taşınır.
 */
const functions = require("firebase-functions/v1");
const { getDb } = require("./shared");
const log = require("./logger");

const {
  PRIVATE_PROFILE_FIELDS,
  UNSPECIFIED_REASON,
  toUidList,
  acceptedReporters,
  normalizeReason,
} = require("./privacy_shared");

/** profile/{uid}/{field} yazıldığında değeri profilePrivate'a taşır. */
function legacyProfileFieldTrigger(field) {
  return functions.database
    .ref(`profile/{uid}/${field}`)
    .onWrite(async (change, context) => {
      if (!change.after.exists()) return null;
      const uid = context.params.uid;
      const value = change.after.val();
      await getDb().ref().update({
        [`profilePrivate/${uid}/${field}`]: value,
        [`profile/${uid}/${field}`]: null,
      });
      log.info("[privacy] moved legacy profile field", { uid, field });
      return null;
    });
}

/** Eski sürüm: toldya/{id}/reportReasons/{uid} → toldyaReports/{id}/{uid}. */
const onLegacyReportReason = functions.database
  .ref("toldya/{toldyaId}/reportReasons/{uid}")
  .onWrite(async (change, context) => {
    if (!change.after.exists()) return null;
    const { toldyaId, uid } = context.params;
    const db = getDb();
    const accepted = acceptedReporters([uid], context);
    if (accepted.length) {
      await db.ref(`toldyaReports/${toldyaId}/${uid}`).update({
        reason: normalizeReason(change.after.val()),
        createdAt: new Date().toISOString(),
      });
    }
    await db.ref(`toldya/${toldyaId}/reportReasons/${uid}`).remove();
    log.info("[privacy] moved legacy report reason", { toldyaId, accepted: accepted.length });
    return null;
  });

/** Eski sürüm: toldya/{id}/reportList dizisi → toldyaReports/{id}/{uid}. */
const onLegacyReportList = functions.database
  .ref("toldya/{toldyaId}/reportList")
  .onWrite(async (change, context) => {
    if (!change.after.exists()) return null;
    const { toldyaId } = context.params;
    const db = getDb();
    const accepted = acceptedReporters(toUidList(change.after.val()), context);
    const now = new Date().toISOString();
    for (const uid of accepted) {
      // Aynı anda gelen reportReasons tetikleyicisinin yazdığı nedeni ezme.
      await db.ref(`toldyaReports/${toldyaId}/${uid}`).transaction((cur) =>
        cur && cur.reason ? cur : { reason: UNSPECIFIED_REASON, createdAt: now },
      );
    }
    await db.ref(`toldya/${toldyaId}/reportList`).remove();
    log.info("[privacy] moved legacy report list", { toldyaId, accepted: accepted.length });
    return null;
  });

const triggers = {
  onLegacyReportReason,
  onLegacyReportList,
};
for (const field of PRIVATE_PROFILE_FIELDS) {
  const name = `onLegacyProfile${field.charAt(0).toUpperCase()}${field.slice(1)}`;
  triggers[name] = legacyProfileFieldTrigger(field);
}

module.exports = {
  PRIVATE_PROFILE_FIELDS,
  UNSPECIFIED_REASON,
  toUidList,
  acceptedReporters,
  normalizeReason,
  triggers,
};
