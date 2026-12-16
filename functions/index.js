const functions = require("firebase-functions/v1");
const { initializeApp, getApps } = require("firebase-admin/app");
const { onRequestJob } = require("./jobs");
const log = require("./logger");

const { runLockPredictionsLogic: runLockPredictionsLogicModule } = require("./jobs_logic");
const { runDistributeWinningsLogic: runDistributeWinningsLogicModule, runStashDripLogic: runStashDripLogicModule } = require("./tokenomics");
const { runLeagueAssignmentLogic: runLeagueAssignmentLogicModule, runWeeklyLeagueResetLogic: runWeeklyLeagueResetLogicModule } = require("./leagues");
const { registerCallables } = require("./callables");
const { runAutoCancelLogic } = require("./auto_cancel");
const { getDb } = require("./shared");

// Cloud Functions ortamında default app yoksa hemen başlat (soğuk start'ta "default app does not exist" önlenir).
// databaseURL, Cloud Functions ortamında FIREBASE_CONFIG'ten otomatik gelir. functions.config() (Runtime Config)
// Mart 2027'de kapandığı ve firebase-functions v7'de kaldırıldığı için artık kullanılmıyor; gerekirse
// DATABASE_URL, functions/.env dosyasıyla verilebilir.
if (!getApps().length) {
  const dbUrl = process.env.DATABASE_URL;
  if (dbUrl) {
    initializeApp({ databaseURL: dbUrl });
  } else {
    initializeApp();
  }
}

/**
 * Zamanlanmış batch: kilit → süre aşımı iptali + iade → kazanç dağıtımı → stash drip.
 * İptal süresi: RTDB settings/autoCancel = { enabled, afterDays } (varsayılan açık, 7 gün; auto_cancel.js).
 * HTTP tetik: `runToldyaBatchJobs` (header `x-toldya-job-secret`).
 */
const SCHEDULE_CRON = "every 30 minutes";

/** Haftalık lig grupları (HTTP, `x-toldya-job-secret`). */
exports.runLeagueAssignment = onRequestJob(async (req, res) => {
  try {
    const result = await runLeagueAssignmentLogicModule();
    res.status(200).json({ ok: true, ...result });
  } catch (e) {
    log.error("runLeagueAssignment error", e);
    res.status(500).json({ ok: false, error: e.message });
  }
}, { secrets: ["JOBS_SHARED_SECRET"] });

/** Haftalık lig sıfırlama (HTTP, `x-toldya-job-secret`). */
exports.runWeeklyLeagueReset = onRequestJob(async (req, res) => {
  try {
    const result = await runWeeklyLeagueResetLogicModule();
    res.status(200).json({ ok: true, ...result });
  } catch (e) {
    log.error("runWeeklyLeagueReset error", e);
    res.status(500).json({ ok: false, error: e.message });
  }
}, { secrets: ["JOBS_SHARED_SECRET"] });

/**
 * Toldya pipeline tek istekte: kilit → dağıtım → stash drip.
 * Eski ayrı HTTP uçları (`runLockPredictions`, `runDistributeWinnings`, `runStashDrip`) kaldırıldı.
 */
exports.runToldyaBatchJobs = onRequestJob(async (req, res) => {
  try {
    const lock = await runLockPredictionsLogicModule();
    const autoCancel = await runAutoCancelLogic({ db: getDb() });
    const distribute = await runDistributeWinningsLogicModule();
    const stash = await runStashDripLogicModule();
    res.status(200).json({ ok: true, lock, autoCancel, distribute, stash });
  } catch (e) {
    log.error("runToldyaBatchJobs error", e);
    res.status(500).json({ ok: false, error: e.message });
  }
}, { secrets: ["JOBS_SHARED_SECRET"] });

// --- Callable (App Check: APP_CHECK_ENFORCE ile açılır, varsayılan kapalı; bkz. app_check.js, docs/APP_CHECK.md) ---
const _callables = registerCallables(functions);
exports.submitStake = _callables.submitStake;
exports.claimDailyBonus = _callables.claimDailyBonus;
exports.deleteAccount = _callables.deleteAccount;
exports.moderateToldya = _callables.moderateToldya;
exports.adminResolveToldya = _callables.adminResolveToldya;
exports.adminDistributeWinningsForToldya = _callables.adminDistributeWinningsForToldya;
exports.disputeToldya = _callables.disputeToldya;
exports.adminReviewDispute = _callables.adminReviewDispute;
exports.adminRunAiResolution = _callables.adminRunAiResolution;

// --- Zamanlanmış: Toldya batch (kilit + dağıtım + stash) ---
exports.scheduledToldyaBatchJobs = functions.pubsub
  .schedule(SCHEDULE_CRON)
  .onRun(async () => {
    try {
      const lock = await runLockPredictionsLogicModule();
      const autoCancel = await runAutoCancelLogic({ db: getDb() });
      const distribute = await runDistributeWinningsLogicModule();
      const stash = await runStashDripLogicModule();
      log.info("[scheduledToldyaBatchJobs] done", { lock, autoCancel, distribute, stash });
    } catch (e) {
      log.error("[scheduledToldyaBatchJobs] error", e);
    }
  });

/**
 * AI sonuçlandırma: kilitli ve sonucu girilmemiş tahminleri Claude'a web aramasıyla sorar.
 * Ayar: RTDB settings/aiResolver.mode = off | suggest (varsayılan) | auto. Ayrıntı: ai_resolver.js.
 * Anahtar: Secret Manager'da ANTHROPIC_API_KEY.
 */
const { runAiResolutionLogic } = require("./ai_resolution_job");
const { askAgent } = require("./ai_agent");
const { FEED_RESULT_LIKE, FEED_RESULT_UNLIKE, STATU_OK } = require("./shared");
exports.scheduledAiResolution = functions
  .runWith({ secrets: ["ANTHROPIC_API_KEY"], timeoutSeconds: 540, memory: "512MB" })
  .pubsub.schedule("every 30 minutes")
  .onRun(async () => {
    try {
      const result = await runAiResolutionLogic({
        db: getDb(),
        askAgent,
        constants: { FEED_RESULT_LIKE, FEED_RESULT_UNLIKE, STATU_OK },
      });
      log.info("[scheduledAiResolution] done", result);
    } catch (e) {
      log.error("[scheduledAiResolution] error", e);
    }
  });

/** Pazar 23:59 UTC: haftalık lig sıfırlama. */
const WEEKLY_LEAGUE_CRON = "59 23 * * 0";
exports.scheduledWeeklyLeagueReset = functions.pubsub
  .schedule(WEEKLY_LEAGUE_CRON)
  .onRun(async () => {
    try {
      const result = await runWeeklyLeagueResetLogicModule();
      log.info("[scheduledWeeklyLeagueReset] done", result);
    } catch (e) {
      log.error("[scheduledWeeklyLeagueReset] error", e);
    }
  });

// --- RTDB tetikleyicileri (FCM) ---
const notifications = require("./notifications");
exports.onPredictionResolved = notifications.onPredictionResolved;
exports.onStakeCreated = notifications.onStakeCreated;
exports.onToldyaRejectedByAdmin = notifications.onToldyaRejectedByAdmin;
exports.onPredictionCancelled = notifications.onPredictionCancelled;
exports.onChatMessageCreated = notifications.onChatMessageCreated;

// --- Profil gizliliği: eski sürümün herkese açık yazdığı kişisel alanları taşır ---
const privacy = require("./privacy");
Object.assign(exports, privacy.triggers);
