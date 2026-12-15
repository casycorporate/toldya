const { computeDistribution, involvedUserIds } = require("./payout");
const {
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
  if (tweet.distributionDone) return "already_done";
  if (tweet.statu !== STATU_OK) return "wrong_statu";
  if (tweet.feedResult !== FEED_RESULT_LIKE && tweet.feedResult !== FEED_RESULT_UNLIKE) return "wrong_result";
  return null;
}

/** Tek bir sonuçlanmış tahmini dağıtır: ilgili profilleri okur, saf hesabı yapar, tek update ile yazar. */
async function distributeOne(key, tweet) {
  const db = getDb();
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
    config: { FEED_RESULT_LIKE, FEED_RESULT_UNLIKE, COMMISSION_RATE, STASH_PAYOUT_RATIO, STREAK_MIN, STREAK_MULTIPLIER },
  });
  await db.ref().update(result.updates);
  return result;
}

async function runDistributeWinningsLogic() {
  const snapshot = await getDb().ref("toldya").once("value");
  const toldyas = snapshot.val();
  if (!toldyas) return { distributed: 0 };

  let distributed = 0;
  for (const [key, tweet] of Object.entries(toldyas)) {
    if (notDistributableReason(tweet)) continue;
    await distributeOne(key, tweet);
    distributed++;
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

  const { totalPool, distributablePool } = await distributeOne(key, tweet);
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

module.exports = { runDistributeWinningsLogic, distributeWinningsForToldyaIdLogic, runStashDripLogic };

