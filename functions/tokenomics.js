const { computeDistribution, involvedUserIds } = require("./payout");
const { XP_RULES, xpUpdatesForAwards } = require("./xp");
const { disputeHoldReason } = require("./disputes");
const {
  admin,
  getDb,
  STATU_OK,
  FEED_RESULT_LIKE,
  FEED_RESULT_UNLIKE,
  COMMISSION_RATE,
  STASH_PAYOUT_RATIO,
  STREAK_MIN,
  STREAK_MULTIPLIER,
  DRIP_AMOUNT,
  DRIP_INTERVAL_MS,
} = require("./shared");
const log = require("./logger");

function notDistributableReason(tweet) {
  if (!tweet) return "not_found";
  if (tweet.parentkey) return "is_reply";
  if (tweet.distributionDone || tweet.distributionClaimedAt) return "already_done";
  if (tweet.statu !== STATU_OK) return "wrong_statu";
  if (tweet.feedResult !== FEED_RESULT_LIKE && tweet.feedResult !== FEED_RESULT_UNLIKE) return "wrong_result";
  return disputeHoldReason(tweet, Date.now());
}

async function readCurrentWeekId() {
  const snap = await getDb().ref("leagues/config/currentWeekId").once("value");
  return snap.val() || null;
}

/** Tek bir sonuçlanmış tahmini dağıtır: ilgili profilleri okur, saf hesabı yapar, tek update ile yazar. */
async function distributeOne(key, tweet, currentWeekId) {
  const db = getDb();
  // Zamanlanmış iş ile admin callable'ı aynı anda çalışırsa çift ödeme olmasın: önce transaction ile sahiplen.
  const claim = await db.ref(`toldya/${key}/distributionClaimedAt`).transaction((cur) => (cur ? undefined : new Date().toISOString()));
  if (!claim.committed) {
    log.warn("[tokenomics] distribution already claimed", { key });
    return null;
  }
  const profiles = {};
  await Promise.all(involvedUserIds(tweet).map(async (uid) => {
    const snap = await db.ref(`profile/${uid}`).once("value");
    if (snap.val()) profiles[uid] = snap.val();
  }));
  const result = computeDistribution({
    key,
    toldya: tweet,
    profiles,
    nowIso: new Date().toISOString(),
    config: {
      FEED_RESULT_LIKE, FEED_RESULT_UNLIKE, COMMISSION_RATE, STASH_PAYOUT_RATIO, STREAK_MIN, STREAK_MULTIPLIER,
      XP_CORRECT_PREDICTION: XP_RULES.CORRECT_PREDICTION,
      XP_CREATOR_RESOLVED: XP_RULES.CREATOR_RESOLVED,
    },
  });
  const xp = xpUpdatesForAwards({
    awards: result.xpAwards,
    profiles,
    currentWeekId,
    increment: (n) => admin.database.ServerValue.increment(n),
  });
  await db.ref().update({ ...result.updates, ...xp });
  return result;
}

async function runDistributeWinningsLogic() {
  const snapshot = await getDb().ref("toldya").once("value");
  const toldyas = snapshot.val();
  if (!toldyas) return { distributed: 0 };

  const currentWeekId = await readCurrentWeekId();
  let distributed = 0;
  for (const [key, tweet] of Object.entries(toldyas)) {
    if (notDistributableReason(tweet)) continue;
    if (await distributeOne(key, tweet, currentWeekId)) distributed++;
  }
  log.info("[tokenomics] distributeWinnings done", { distributed });
  return { distributed };
}

async function distributeWinningsForToldyaIdLogic(toldyaId) {
  const key = String(toldyaId || "").trim();
  if (!key) return { distributed: 0, reason: "missing_toldyaId" };

  const snap = await getDb().ref(`toldya/${key}`).once("value");
  const tweet = snap.val();
  const reason = notDistributableReason(tweet);
  if (reason) return { distributed: 0, reason };

  const result = await distributeOne(key, tweet, await readCurrentWeekId());
  if (!result) return { distributed: 0, reason: "already_claimed" };
  const { totalPool, distributablePool } = result;
  log.info("[tokenomics] distributeWinnings one", { key, totalPool, distributablePool });
  return { distributed: 1 };
}

async function runStashDripLogic() {
  const profileRef = getDb().ref("profile");
  const snapshot = await profileRef.once("value");
  const profiles = snapshot.val();
  if (!profiles) return { dripped: 0 };

  const now = Date.now();
  const updates = {};
  let processedCount = 0;

  for (const [uid, profile] of Object.entries(profiles)) {
    if (!profile) continue;
    const peg = profile.pegCount || 0;
    if (peg !== 0) continue;
    const stash = profile.stashCount || 0;
    if (stash <= 0) continue;

    const lastDrip = profile.lastStashDripAt ? new Date(profile.lastStashDripAt).getTime() : 0;
    const timeSinceLastDrip = now - lastDrip;
    if (timeSinceLastDrip < DRIP_INTERVAL_MS) continue;

    const dripAmount = Math.min(DRIP_AMOUNT, stash);
    updates[`profile/${uid}/pegCount`] = dripAmount;
    updates[`profile/${uid}/stashCount`] = stash - dripAmount;
    updates[`profile/${uid}/lastStashDripAt`] = new Date().toISOString();
    processedCount++;
  }

  if (Object.keys(updates).length > 0) {
    await getDb().ref().update(updates);
  }
  log.info("[tokenomics] stashDrip done", { dripped: processedCount });
  return { dripped: processedCount };
}

module.exports = { readCurrentWeekId, runDistributeWinningsLogic, distributeWinningsForToldyaIdLogic, runStashDripLogic };

