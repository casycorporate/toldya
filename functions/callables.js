const log = require("./logger");
const { callableRunOptions, withAppCheckLog } = require("./app_check");
const {
  getDb,
  ServerValue,
  getAuth,
  safeString,
  cleanText,
  deepSanitize,
  sumOfVote,
  getRankMultiplier,
  STATU_LIVE,
  STATU_LOCKED,
  STATU_OK,
  STATU_PENDING_ADMIN_REVIEW,
  STATU_REJECTED_BY_ADMIN,
  STATU_CANCELLED,
  FEED_RESULT_LIKE,
  FEED_RESULT_UNLIKE,
  POOL_THRESHOLD,
  MAX_STAKE_SMALL_POOL,
  DAILY_BONUS_AMOUNT,
} = require("./shared");
const { distributeWinningsForToldyaIdLogic, readCurrentWeekId } = require("./tokenomics");
const { XP_RULES, xpUpdates } = require("./xp");
const { resolutionFields, buildDispute, buildReviewDecision } = require("./disputes");
const { runAiResolutionLogic } = require("./ai_resolution_job");
const { askAgent } = require("./ai_agent");

/** disputes.js hata kodlarını kullanıcıya gösterilecek HttpsError'a çevirir. */
function disputeError(functions, err) {
  const map = {
    note_too_short: ["invalid-argument", "Sonuç gerekçesi en az 10 karakter olmalı."],
    note_too_long: ["invalid-argument", "Sonuç gerekçesi en fazla 500 karakter olabilir."],
    source_invalid: ["invalid-argument", "Kaynak linki geçerli bir http(s) adresi olmalı."],
    source_too_long: ["invalid-argument", "Kaynak linki çok uzun."],
    reason_too_short: ["invalid-argument", "İtiraz gerekçesi en az 5 karakter olmalı."],
    reason_too_long: ["invalid-argument", "İtiraz gerekçesi en fazla 300 karakter olabilir."],
    not_resolved: ["failed-precondition", "Bu tahmin henüz sonuçlanmadı."],
    already_distributed: ["failed-precondition", "Puanlar dağıtıldı; itiraz süresi bitti."],
    window_closed: ["failed-precondition", "İtiraz süresi bitti."],
    not_participant: ["permission-denied", "Yalnızca bu tahmine katılanlar itiraz edebilir."],
    is_owner: ["permission-denied", "Kendi tahmininize itiraz edemezsiniz."],
    already_disputed: ["already-exists", "Bu tahmine zaten itiraz ettiniz."],
    not_under_review: ["failed-precondition", "Bu tahmin incelemede değil."],
    invalid_decision: ["invalid-argument", "decision uphold|overturn olmalı."],
  };
  const hit = map[err && err.message];
  if (hit) return new functions.https.HttpsError(hit[0], hit[1]);
  return err;
}

function registerCallables(functions) {
  // App Check zorunluluğu `APP_CHECK_ENFORCE` ile açılır (bkz. app_check.js); varsayılan kapalı.
  const submitStake = functions.runWith(callableRunOptions("submitStake")).https.onCall(withAppCheckLog("submitStake", async (data, context) => {
    try {
      if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
      }
      const userId = safeString(context.auth.uid).trim() || context.auth.uid;
      const rawToldyaId = data?.toldyaId ?? data?.tweetId;
      const toldyaId = safeString(String(rawToldyaId || "")).trim() || rawToldyaId;
      const side = data?.side;
      const amount = typeof data?.amount === "number" ? Math.floor(data.amount) : parseInt(data?.amount, 10);

      if (!toldyaId || (side !== FEED_RESULT_LIKE && side !== FEED_RESULT_UNLIKE) || !Number.isInteger(amount) || amount <= 0) {
        throw new functions.https.HttpsError("invalid-argument", "Geçersiz tahmin puanı veya parametre.");
      }

      const tweetSnap = await getDb().ref(`toldya/${toldyaId}`).once("value");
      const tweet = tweetSnap.val();
      if (!tweet || tweet.parentkey) {
        throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");
      }
      if (tweet.statu !== STATU_LIVE) {
        throw new functions.https.HttpsError("failed-precondition", "Bu tahmine artık katılım kapatıldı.");
      }

      // Bir tahminde kullanıcı yalnızca tek tarafa katılım gösterebilir
      const likeList = Array.isArray(tweet.likeList) ? tweet.likeList : [];
      const unlikeList = Array.isArray(tweet.unlikeList) ? tweet.unlikeList : [];
      const inLike = likeList.some((e) => (e && (e.userId || e)) === userId);
      const inUnlike = unlikeList.some((e) => (e && (e.userId || e)) === userId);
      if (side === FEED_RESULT_LIKE && inUnlike) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Bu tahminde zaten Hayır tarafını seçtiniz. Bir tahminde yalnızca tek tarafı seçebilirsiniz."
        );
      }
      if (side === FEED_RESULT_UNLIKE && inLike) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Bu tahminde zaten Evet tarafını seçtiniz. Bir tahminde yalnızca tek tarafı seçebilirsiniz."
        );
      }

      const profileSnap = await getDb().ref(`profile/${userId}`).once("value");
      const profile = profileSnap.val();
      if (!profile) {
        throw new functions.https.HttpsError("not-found", "Profil bulunamadı.");
      }

      const spendableBalance = profile.pegCount || 0;
      // TEMP: Aggressive max stake cap = 75% of spendable balance.
      // (Rank/pool limits are intentionally disabled for now; can be re-enabled later.)
      const maxStake = Math.floor(spendableBalance * 0.75);
      if (amount > maxStake) {
        throw new functions.https.HttpsError(
          "resource-exhausted",
          `En fazla bakiyenizin %75'ini yatırabilirsiniz. (Maks: ${maxStake})`
        );
      }
      if (amount > spendableBalance) {
        throw new functions.https.HttpsError("resource-exhausted", "Yetersiz bakiye.");
      }

      // Pool-size based cap temporarily disabled.

      // 1) Bakiyeyi transaction ile düş: aynı anda gelen iki katılım aynı bakiyeyi iki kez harcayamaz.
      const balanceTx = await getDb().ref(`profile/${userId}/pegCount`).transaction((cur) => {
        // İlk çağrı önbelleksiz (null) gelebilir; null yazmak denemesi sunucu değeri farklıysa yeniden çalıştırır.
        if (cur === null) return null;
        const bal = Number(cur) || 0;
        if (amount > Math.floor(bal * 0.75) || amount > bal) return; // iptal
        return bal - amount;
      });
      if (!balanceTx.committed || balanceTx.snapshot.val() === null) {
        throw new functions.https.HttpsError("resource-exhausted", "Yetersiz bakiye.");
      }
      const newBalance = balanceTx.snapshot.val();

      // 2) Katılım listesini transaction ile güncelle (eşzamanlı katılımlar birbirini ezmesin).
      const listKey = side === FEED_RESULT_LIKE ? "likeList" : "unlikeList";
      const cleanUserId = safeString(userId).trim() || userId;
      let isFirstEntry = false;
      let listTx;
      try {
        listTx = await getDb().ref(`toldya/${toldyaId}/${listKey}`).transaction((cur) => {
          const rawList = Array.isArray(cur) ? cur : (cur && typeof cur === "object" ? Object.values(cur) : []);
          const list = rawList
            .filter((e) => e != null)
            .map((e) => ({ userId: safeString(e.userId || e || "").trim() || String(e.userId || e), pegCount: e.pegCount || 0 }));
          const idx = list.findIndex((e) => e.userId === cleanUserId);
          isFirstEntry = idx < 0;
          if (idx >= 0) list[idx] = { userId: cleanUserId, pegCount: list[idx].pegCount + amount };
          else list.push({ userId: cleanUserId, pegCount: amount });
          return list;
        });
      } catch (e) {
        listTx = { committed: false, error: e };
      }
      if (!listTx.committed) {
        await getDb().ref(`profile/${userId}/pegCount`).set(ServerValue.increment(amount));
        log.error("submitStake list transaction failed; refunded", { toldyaId, userId, err: listTx.error && listTx.error.message });
        throw new functions.https.HttpsError("aborted", "Katılım kaydedilemedi, puanınız iade edildi. Tekrar deneyin.");
      }

      const notifUserId = safeString(tweet.userId || "").trim() || "unknown";
      const updates = {};
      if (isFirstEntry) {
        updates[`toldya/${toldyaId}/${listKey === "likeList" ? "likeCount" : "unlikeCount"}`] = ServerValue.increment(1);
      }

      // Bildirim: sadece başkası katılım gösterdiğinde yaz
      if (userId !== notifUserId) {
        updates[`notification/${notifUserId}/${toldyaId}`] = {
          type: side === FEED_RESULT_LIKE ? "NotificationType.Like" : "NotificationType.UnLike",
          updatedAt: new Date().toISOString(),
        };
      }

      // İlk katılım XP kazandırır (aynı tarafa ekleme yapmak yeniden XP vermez).
      if (isFirstEntry) {
        Object.assign(updates, xpUpdates({
          userId,
          profile,
          amount: XP_RULES.PARTICIPATE,
          currentWeekId: await readCurrentWeekId(),
          increment: (n) => ServerValue.increment(n),
        }));
      }

      const safeUpdates = {};
      for (const [path, val] of Object.entries(updates)) {
        const cleanPath = safeString(String(path)).trim() || path;
        safeUpdates[cleanPath] = deepSanitize(val);
      }
      if (Object.keys(safeUpdates).length > 0) await getDb().ref().update(safeUpdates);

      const newStashBalance = profile.stashCount || 0;
      return { ok: true, newBalance, newStashBalance, message: "Tahmin katılımı kabul edildi." };
    } catch (err) {
      if (err instanceof functions.https.HttpsError) throw err;
      log.error("submitStake callable error", err);
      throw new functions.https.HttpsError("internal", err.message || "Tahmin katılımı işlenirken hata oluştu.");
    }
  }));

  const claimDailyBonus = functions.runWith(callableRunOptions("claimDailyBonus")).https.onCall(withAppCheckLog("claimDailyBonus", async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
    }
    const userId = context.auth.uid;
    const profileSnap = await getDb().ref(`profile/${userId}`).once("value");
    const profile = profileSnap.val();
    if (!profile) {
      throw new functions.https.HttpsError("not-found", "Profil bulunamadı.");
    }

    const now = new Date();
    const lastClaim = profile.lastDailyClaimAt ? new Date(profile.lastDailyClaimAt) : null;
    const sameDay = lastClaim &&
      lastClaim.getUTCFullYear() === now.getUTCFullYear() &&
      lastClaim.getUTCMonth() === now.getUTCMonth() &&
      lastClaim.getUTCDate() === now.getUTCDate();

    if (sameDay) {
      throw new functions.https.HttpsError("resource-exhausted", "Bugünkü bonusu zaten aldınız.");
    }

    const currentPeg = profile.pegCount || 0;
    const newPeg = currentPeg + DAILY_BONUS_AMOUNT;
    const updates = {
      [`profile/${userId}/pegCount`]: newPeg,
      [`profile/${userId}/lastDailyClaimAt`]: now.toISOString(),
    };
    await getDb().ref().update(updates);

    return { ok: true, newBalance: newPeg, message: `Günlük bonus: +${DAILY_BONUS_AMOUNT} token.` };
  }));

  // --- Callable: deleteAccount – Kullanıcı hesabını güvenli şekilde sil ---
  // Store requirement: Risky/destructive action must be real + auth-protected.
  const deleteAccount = functions.runWith(callableRunOptions("deleteAccount")).https.onCall(withAppCheckLog("deleteAccount", async (data, context) => {
    try {
      if (!context?.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
      }

      const uid = safeString(context.auth.uid).trim() || context.auth.uid;
      if (!uid) {
        throw new functions.https.HttpsError("invalid-argument", "Geçersiz uid.");
      }

      const db = getDb();
      const updates = {};

      // Delete user-owned RTDB data first.
      updates[`profile/${uid}`] = null;
      updates[`profilePrivate/${uid}`] = null;
      updates[`userFavorites/${uid}`] = null;
      updates[`notification/${uid}`] = null;
      // follower entries where this uid is the followedUserId
      updates[`followers/${uid}`] = null;

      // Delete toldya content owned by this user.
      // Schema (see functions/NOTIFICATIONS_README.md):
      // toldya/{toldyaId} → { ..., userId: sahibin uid }
      const toldyaSnap = await db.ref("toldya").orderByChild("userId").equalTo(uid).once("value");
      if (toldyaSnap?.exists()) {
        const toldyaIds = [];
        toldyaSnap.forEach((child) => {
          if (child?.key) toldyaIds.push(child.key);
        });

        for (const toldyaId of toldyaIds) {
          updates[`toldya/${toldyaId}`] = null;
          // Best-effort: remove moderation/audit logs stored per toldyaId.
          updates[`moderationLogs/${toldyaId}`] = null;
          updates[`toldyaReports/${toldyaId}`] = null;
        }
      }

      // Apply all RTDB deletions in one update call.
      await db.ref().update(updates);

      // Delete Firebase Auth user last (server-side admin).
      await getAuth().deleteUser(uid);

      return { ok: true };
    } catch (err) {
      if (err instanceof functions.https.HttpsError) throw err;
      // Best-effort: provide a deterministic error code.
      const message = err?.message || "Hesap silinirken hata oluştu.";
      throw new functions.https.HttpsError("internal", message);
    }
  }));

  // --- Admin moderation: Manual approve/reject for statu=6 ---
  const moderateToldya = functions.runWith(callableRunOptions("moderateToldya")).https.onCall(withAppCheckLog("moderateToldya", async (data, context) => {
    const reqId = safeString(String(context?.rawRequest?.headers?.["x-cloud-trace-context"] || "")).split("/")[0] || "";
    let _stage = "init";
    const stageLog = (stage, meta = {}) => {
      _stage = stage;
      // Debug-only: keep prod logs clean
      log.debug("[moderateToldya]", deepSanitize({ stage, reqId, ...meta }));
    };

    try {

      stageLog("start", { hasAuth: !!context.auth });
      if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
      }
      const uid = safeString(context.auth.uid).trim() || context.auth.uid;
      stageLog("auth_ok", { uid });

      // Temporary admin authorization: RTDB `profile/{uid}/isAdmin == true`
      let isAdmin = false;
      try {
        const adminSnap = await getDb().ref(`profile/${uid}/isAdmin`).once("value");
        const v = adminSnap.val();
        isAdmin = v === true || v === 1 || v === "true";
      } catch (_) {}
      if (!isAdmin) {
        stageLog("deny_not_admin", {});
        throw new functions.https.HttpsError("permission-denied", "Yetkisiz işlem.");
      }
      stageLog("admin_ok", {});

      const rawId = data?.toldyaId ?? data?.postId ?? data?.id;
      const toldyaId = safeString(String(rawId || "")).trim();
      if (!toldyaId) {
        stageLog("bad_input_no_toldyaId", { rawId: String(rawId || "") });
        throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");
      }

      const decisionRaw = safeString(String(data?.decision || "")).trim().toLowerCase();
      const decision = decisionRaw === "approve" ? "approve" : (decisionRaw === "reject" ? "reject" : "");
      if (!decision) {
        stageLog("bad_input_decision", { decisionRaw });
        throw new functions.https.HttpsError("invalid-argument", "decision approve|reject olmalı.");
      }
      stageLog("input_ok", { toldyaId, decision });

    const reasonRaw = data?.reason;
    const reason = reasonRaw == null ? "" : cleanText(reasonRaw).trim();

    const topicInput = data?.topic != null ? safeString(String(data.topic)).trim() : "";
    const endDateInput = data?.endDate != null ? safeString(String(data.endDate)).trim() : "";
    const collateralAmountInput = data?.collateralAmount;
    // Debug-only visibility (stageLog is debug-gated)
    stageLog("payload_flags", {
      hasTopicInput: !!topicInput,
      hasEndDateInput: !!endDateInput,
    });

    function parseIsoUtc(str, fieldName) {
      if (!str) return null;
      const d = new Date(str);
      if (isNaN(d.getTime())) throw new functions.https.HttpsError("invalid-argument", `${fieldName} geçersiz (ISO olmalı).`);
      return d;
    }

    const toldyaRef = getDb().ref(`toldya/${toldyaId}`);
    const at = new Date().toISOString();

    // Pre-read to compute/validate final approve fields (backend is single source of truth).
    let pre = null;
    try {
      const snap = await toldyaRef.once("value");
      pre = snap.val();
    } catch (_) {}

    if (!pre) throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");
    if (pre.parentkey) throw new functions.https.HttpsError("failed-precondition", "Yorum moderasyonu desteklenmiyor.");
    stageLog("pre_read_ok", {
      statu: pre.statu,
      hasManual: !!pre.manualModerationAt,
      hasTopic: !!pre.topic,
      hasEndDate: !!pre.endDate,
    });
    const preStatuNum = Number(pre.statu);

    let approveFinal = null;
    if (decision === "approve") {
      // Topic: tüm onaylanan kayıtlar için "genel" olarak ayarlanır.
      const finalTopic = "genel";

      // Tarih: tahmin bitişi (endDate). Bu ana kadar katılım; sonra kilit (job). Sonuç adminResolveToldya.
      const userEventRaw =
        endDateInput ||
        safeString(String(pre.endDate || pre.resolutionDate || "")).trim();
      if (!userEventRaw) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "MISSING_USER_EVENT_DATE",
          { missing: { userEventDate: true } }
        );
      }

      const now = new Date();
      const eventD = parseIsoUtc(userEventRaw, "userEventDate");
      const endD = eventD;
      if (endD <= now) throw new functions.https.HttpsError("failed-precondition", "Tahmin bitişi gelecekte olmalı.");

      let collateralAmount = null;
      if (collateralAmountInput != null) {
        const n = Number(collateralAmountInput);
        if (!Number.isFinite(n) || n < 0) {
          throw new functions.https.HttpsError("invalid-argument", "collateralAmount geçersiz.");
        }
        collateralAmount = n;
      }

      approveFinal = {
        topic: finalTopic,
        endDate: endD.toISOString(),
        collateralAmount,
      };
    }

    // Concurrency-safe update without full-node transaction:
    // 1) Atomically change statu from 6 -> 0/7 (less contention than entire toldya node)
    // 2) Then update remaining fields (manualModerationAt/by/decision + required fields)
    const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
    const maxTxAttempts = 12;
    const jitter = () => Math.floor(Math.random() * 101); // 0-100ms

    const targetStatu = decision === "approve" ? STATU_LIVE : STATU_REJECTED_BY_ADMIN;
    const statuRef = getDb().ref(`toldya/${toldyaId}/statu`);

    let committed = false;
    let lastStatuSeen = null;
    for (let attempt = 1; attempt <= maxTxAttempts; attempt++) {
      const tx = await statuRef.transaction((cur) => {
        lastStatuSeen = cur;
        // If child `statu` is temporarily missing but parent snapshot says it's pending,
        // treat it as pending to self-heal missing child field.
        const n = (cur == null && preStatuNum === STATU_PENDING_ADMIN_REVIEW) ? STATU_PENDING_ADMIN_REVIEW : Number(cur);
        if (n !== STATU_PENDING_ADMIN_REVIEW) return; // abort
        return targetStatu;
      }, undefined, false);

      if (tx?.committed) {
        committed = true;
        stageLog("statu_tx_committed", { attempt, from: STATU_PENDING_ADMIN_REVIEW, to: targetStatu });
        break;
      }

      // If not committed and still looks pending (rare), retry with backoff.
      const n = Number(lastStatuSeen);
      if (n !== STATU_PENDING_ADMIN_REVIEW) {
        stageLog("statu_tx_abort_wrong_statu", { attempt, statu: lastStatuSeen, expected: STATU_PENDING_ADMIN_REVIEW });
        break;
      }
      const backoffMs = Math.min(150 * attempt, 1200) + jitter();
      stageLog("statu_tx_retry", { attempt, backoffMs });
      await sleep(backoffMs);
    }

    if (!committed) {
      // Best-effort read for richer error
      const snap = await toldyaRef.once("value");
      const cur = snap.val();
      if (!cur) throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");
      if (cur.parentkey) throw new functions.https.HttpsError("failed-precondition", "Yorum moderasyonu desteklenmiyor.");
      if (cur.manualModerationAt) {
        stageLog("already_moderated", { manualModerationAt: cur.manualModerationAt, manualModerationBy: cur.manualModerationBy || "" });
        throw new functions.https.HttpsError(
          "already-exists",
          "Zaten moderasyon yapılmış.",
          { manualModerationAt: cur.manualModerationAt, manualModerationBy: cur.manualModerationBy || "" }
        );
      }
      const statuNum = Number(cur.statu);
      if (statuNum !== STATU_PENDING_ADMIN_REVIEW) {
        stageLog("wrong_statu", { statu: cur.statu, expected: STATU_PENDING_ADMIN_REVIEW });
        throw new functions.https.HttpsError(
          "failed-precondition",
          "Bu kayıt bekleyen durumda değil.",
          { statu: cur.statu, expected: STATU_PENDING_ADMIN_REVIEW }
        );
      }
      stageLog("statu_tx_not_committed_race", {});
      throw new functions.https.HttpsError(
        "aborted",
        "CONCURRENT_UPDATE_RETRY",
        { toldyaId, hint: "race-condition", canRetry: true }
      );
    }

    // Apply remaining fields (merge update; should not conflict with other writers).
    const updates = {
      manualModerationAt: at,
      manualModerationBy: uid,
      manualModerationDecision: decision,
      manualModerationReason: reason || "",
    };
    if (decision === "approve") {
      updates.topic = approveFinal.topic;
      updates.endDate = approveFinal.endDate;
      if (approveFinal.collateralAmount != null) updates.collateralAmount = approveFinal.collateralAmount;
    }
    await toldyaRef.update(updates);

    const appliedDecision = decision;
    const finalSnapshotForClient = {
      statu: targetStatu,
      topic: updates.topic || "",
      endDate: updates.endDate || "",
    };
    stageLog("update_done", { decision: appliedDecision });
      // Append-only audit log
      try {
        const logRef = getDb().ref(`moderationLogs/${toldyaId}`).push();
        await logRef.set(deepSanitize({
          by: uid,
          at,
          decision,
          reason: reason || "",
          source: "admin",
        }));
      } catch (e) {
        // Do not fail moderation; audit is best-effort but important to log.
        log.warn("moderationLogs write failed", { toldyaId, message: e.message });
      }

      stageLog("done", {});
      return { ok: true, decision: appliedDecision, toldya: finalSnapshotForClient };
    } catch (e) {
      // Log exact thrown error (HttpsError or unexpected) with last stage.
      const code = e?.code || e?.details?.code || "";
      const message = e?.message || "";
      const details = e?.details || e?.metadata || null;
      log.error("[moderateToldya]", deepSanitize({ stage: "error", lastStage: _stage, reqId, code, message, details }));
      throw e;
    }
  }));

  async function _requireAdmin(uid) {
    let isAdmin = false;
    try {
      const adminSnap = await getDb().ref(`profile/${uid}/isAdmin`).once("value");
      const v = adminSnap.val();
      isAdmin = v === true || v === 1 || v === "true";
    } catch (_) {}
    if (!isAdmin) throw new functions.https.HttpsError("permission-denied", "Yetkisiz işlem.");
  }

  const adminResolveToldya = functions.runWith(callableRunOptions("adminResolveToldya")).https.onCall(withAppCheckLog("adminResolveToldya", async (data, context) => {
    if (!context?.auth) throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
    const uid = safeString(context.auth.uid).trim() || context.auth.uid;
    await _requireAdmin(uid);

    const rawId = data?.toldyaId ?? data?.postId ?? data?.id;
    const toldyaId = safeString(String(rawId || "")).trim();
    if (!toldyaId) throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");

    const resultRaw = data?.feedResult ?? data?.result;
    const feedResult = Number(resultRaw);
    if (feedResult !== FEED_RESULT_LIKE && feedResult !== FEED_RESULT_UNLIKE) {
      throw new functions.https.HttpsError("invalid-argument", "feedResult 1|2 olmalı.");
    }

    const toldyaRef = getDb().ref(`toldya/${toldyaId}`);
    const snap = await toldyaRef.once("value");
    const cur = snap.val();
    if (!cur) throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");
    if (cur.parentkey) throw new functions.https.HttpsError("failed-precondition", "Yorum sonuçlandırma desteklenmiyor.");
    if (cur.feedResult != null) throw new functions.https.HttpsError("already-exists", "Zaten sonuçlandırılmış.");

    const statu = Number(cur.statu);
    if (statu === STATU_CANCELLED) {
      throw new functions.https.HttpsError("failed-precondition", "Tahmin süre aşımıyla iptal edildi, puanlar iade edildi.");
    }
    if (statu !== STATU_LOCKED && statu !== 1 && statu !== STATU_OK) {
      throw new functions.https.HttpsError("failed-precondition", "Tahmin sonuçlandırma için uygun değil.");
    }

    const nowMs = Date.now();
    let extra;
    try {
      extra = resolutionFields({
        note: data?.resolutionNote,
        sourceUrl: data?.resolutionSourceUrl,
        nowMs,
      });
    } catch (e) {
      throw disputeError(functions, e);
    }
    const fields = deepSanitize({
      feedResult,
      statu: STATU_OK,
      resolutionSource: "manual_admin",
      resolutionBy: uid,
      resolvedAt: new Date(nowMs).toISOString(),
      ...extra,
    });
    // Okuma ile yazma arasında AI ajanı sonucu girmiş ya da tahmin süre aşımıyla iptal edilip puanlar
    // iade edilmiş olabilir (auto_cancel.js). Transaction yalnız hâlâ sonuç bekliyorsa yazar.
    let conflict = null;
    const tx = await toldyaRef.transaction((t) => {
      conflict = null;
      if (t === null) return null;
      if (t.feedResult != null) {
        conflict = "already_resolved";
        return undefined;
      }
      const s = Number(t.statu);
      if (s !== STATU_LOCKED && s !== 1 && s !== STATU_OK) {
        conflict = s === STATU_CANCELLED ? "cancelled" : "wrong_statu";
        return undefined;
      }
      return { ...t, ...fields };
    });
    if (conflict === "already_resolved") throw new functions.https.HttpsError("already-exists", "Zaten sonuçlandırılmış.");
    if (conflict === "cancelled") {
      throw new functions.https.HttpsError("failed-precondition", "Tahmin süre aşımıyla iptal edildi, puanlar iade edildi.");
    }
    if (!tx.committed || conflict) throw new functions.https.HttpsError("failed-precondition", "Tahmin sonuçlandırma için uygun değil.");

    return { ok: true, toldyaId, feedResult, statu: STATU_OK };
  }));

  const adminDistributeWinningsForToldya = functions.runWith(callableRunOptions("adminDistributeWinningsForToldya")).https.onCall(withAppCheckLog("adminDistributeWinningsForToldya", async (data, context) => {
    if (!context?.auth) throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
    const uid = safeString(context.auth.uid).trim() || context.auth.uid;
    await _requireAdmin(uid);

    const rawId = data?.toldyaId ?? data?.postId ?? data?.id;
    const toldyaId = safeString(String(rawId || "")).trim();
    if (!toldyaId) throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");

    const result = await distributeWinningsForToldyaIdLogic(toldyaId);
    return { ok: true, toldyaId, ...deepSanitize(result) };
  }));

  /** Katılımcının sonuca itirazı (gerekçeli, tahmin başına bir kez, pencere açıkken). */
  const disputeToldya = functions.runWith(callableRunOptions("disputeToldya")).https.onCall(withAppCheckLog("disputeToldya", async (data, context) => {
    if (!context?.auth) throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
    const uid = safeString(context.auth.uid).trim() || context.auth.uid;
    const toldyaId = safeString(String(data?.toldyaId || "")).trim();
    if (!toldyaId) throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");

    const snap = await getDb().ref(`toldya/${toldyaId}`).once("value");
    const toldya = snap.val();
    if (!toldya || toldya.parentkey) throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");

    let result;
    try {
      result = buildDispute({ key: toldyaId, toldya, userId: uid, reason: data?.reason, nowMs: Date.now(), statuOk: STATU_OK });
    } catch (e) {
      throw disputeError(functions, e);
    }
    await getDb().ref().update(deepSanitize(result.updates));
    if (result.triggersReview) log.info("[disputes] review started", { toldyaId, count: result.disputeCount });
    return { ok: true, disputeCount: result.disputeCount, threshold: result.threshold, underReview: result.triggersReview };
  }));

  /** Admin: incelemedeki tahmin için sonucu onayla ya da tersine çevir. */
  const adminReviewDispute = functions.runWith(callableRunOptions("adminReviewDispute")).https.onCall(withAppCheckLog("adminReviewDispute", async (data, context) => {
    if (!context?.auth) throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
    const uid = safeString(context.auth.uid).trim() || context.auth.uid;
    await _requireAdmin(uid);
    const toldyaId = safeString(String(data?.toldyaId || "")).trim();
    if (!toldyaId) throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");

    const snap = await getDb().ref(`toldya/${toldyaId}`).once("value");
    const toldya = snap.val();
    if (!toldya) throw new functions.https.HttpsError("not-found", "Tahmin bulunamadı.");

    let updates;
    try {
      updates = buildReviewDecision({
        key: toldyaId,
        toldya,
        decision: data?.decision,
        note: data?.note,
        adminId: uid,
        nowMs: Date.now(),
        like: FEED_RESULT_LIKE,
        unlike: FEED_RESULT_UNLIKE,
      });
    } catch (e) {
      throw disputeError(functions, e);
    }
    await getDb().ref().update(deepSanitize(updates));
    return { ok: true, toldyaId, decision: data?.decision };
  }));

  /** Admin: tek bir kilitli tahmin için AI ajanını hemen çalıştırır (deneme sınırı ve beklemeler atlanır). */
  const adminRunAiResolution = functions
    .runWith(callableRunOptions("adminRunAiResolution", { secrets: ["ANTHROPIC_API_KEY"], timeoutSeconds: 300, memory: "512MB" }))
    .https.onCall(withAppCheckLog("adminRunAiResolution", async (data, context) => {
      if (!context?.auth) throw new functions.https.HttpsError("unauthenticated", "Oturum açmanız gerekir.");
      const uid = safeString(context.auth.uid).trim() || context.auth.uid;
      await _requireAdmin(uid);
      const toldyaId = safeString(String(data?.toldyaId || "")).trim();
      if (!toldyaId) throw new functions.https.HttpsError("invalid-argument", "toldyaId zorunludur.");
      const out = await runAiResolutionLogic({
        db: getDb(),
        askAgent,
        onlyKey: toldyaId,
        constants: { FEED_RESULT_LIKE, FEED_RESULT_UNLIKE, STATU_OK },
      });
      const r = out.results[0] || {};
      if (r.skipped) throw new functions.https.HttpsError("failed-precondition", `AI çalıştırılamadı: ${r.skipped}`);
      if (r.error) throw new functions.https.HttpsError("unavailable", "AI ajanı şu an yanıt veremedi, sonra tekrar deneyin.");
      return { ok: true, toldyaId, mode: out.mode, ...r };
    }));

  return {
    submitStake,
    claimDailyBonus,
    deleteAccount,
    moderateToldya,
    adminResolveToldya,
    adminDistributeWinningsForToldya,
    disputeToldya,
    adminReviewDispute,
    adminRunAiResolution,
  };
}

module.exports = { registerCallables };

