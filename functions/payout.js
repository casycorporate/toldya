/**
 * Pari-mutuel dağıtımın saf (Firebase'e dokunmayan) hesabı.
 * tokenomics.js bu fonksiyonu kullanır; test/payout.test.js doğrudan test eder.
 */

const DEFAULTS = {
  FEED_RESULT_LIKE: 1,
  FEED_RESULT_UNLIKE: 2,
  COMMISSION_RATE: 0.05,
  STASH_PAYOUT_RATIO: 0.3,
  STREAK_MIN: 3,
  STREAK_MULTIPLIER: 1.2,
  XP_CORRECT_PREDICTION: 25,
  XP_CREATOR_RESOLVED: 5,
};

function entryUserId(el) {
  if (el == null) return "";
  const raw = typeof el === "object" ? el.userId : el;
  return raw != null ? String(raw).trim() : "";
}

function entryPeg(el) {
  return el && typeof el === "object" && Number.isFinite(el.pegCount) ? el.pegCount : 0;
}

/** RTDB sunucu tarafı artırma işareti (admin.database.ServerValue.increment ile aynı biçim). */
function serverIncrement(n) {
  return { ".sv": { increment: n } };
}

function sumPeg(list) {
  return (Array.isArray(list) ? list : []).reduce((s, e) => s + Math.max(0, entryPeg(e)), 0);
}

/**
 * Bir sonuçlanmış tahmin için profil güncellemelerini hesaplar.
 *
 * @param {object} params
 * @param {string} params.key        toldya anahtarı
 * @param {object} params.toldya     toldya kaydı (likeList, unlikeList, feedResult, userId)
 * @param {object} params.profiles   userId -> profil (yalnızca okunan alanlar: pegCount, stashCount, currentStreak, predictorScore)
 * @param {string} params.nowIso     zaman damgası
 * @param {object} [params.config]   sabitler (varsayılan: DEFAULTS)
 * @param {(n:number)=>any} [params.increment]  bakiye/skor alanları için atomik artış (varsayılan: serverIncrement).
 *   Mutlak değer yazmak, aynı anda yapılan bir katılımın bakiye düşüşünü ezebilirdi.
 * @returns {{updates: object, xpAwards: object, totalPool: number, distributablePool: number, paidOut: number}}
 *   xpAwards: userId -> kazanılan XP (yazımı xp.js yapar; artış atomik olmalı)
 */
function computeDistribution({ key, toldya, profiles, nowIso, config = {}, increment = serverIncrement }) {
  const c = { ...DEFAULTS, ...config };
  const likeList = Array.isArray(toldya.likeList) ? toldya.likeList : [];
  const unlikeList = Array.isArray(toldya.unlikeList) ? toldya.unlikeList : [];
  const isLike = toldya.feedResult === c.FEED_RESULT_LIKE;
  const winningList = isLike ? likeList : unlikeList;
  const losingList = isLike ? unlikeList : likeList;

  const totalPool = sumPeg(likeList) + sumPeg(unlikeList);
  const distributablePool = Math.round(totalPool * (1 - c.COMMISSION_RATE));

  // Aynı kullanıcı listede birden fazla görünürse (eski veri) payları birleştir;
  // aksi halde ikinci güncelleme birinciyi ezer ve ödeme kaybolur.
  const winnerStakes = new Map();
  for (const el of winningList) {
    const uid = entryUserId(el);
    const peg = entryPeg(el);
    if (!uid || peg <= 0) continue;
    winnerStakes.set(uid, (winnerStakes.get(uid) || 0) + peg);
  }
  const winningTotal = [...winnerStakes.values()].reduce((s, v) => s + v, 0);

  const updates = {};
  const xpAwards = {};
  const addXp = (uid, n) => {
    if (n > 0) xpAwards[uid] = (xpAwards[uid] || 0) + n;
  };
  let paidOut = 0;

  if (winningTotal > 0) {
    for (const [userId, stake] of winnerStakes) {
      const user = profiles[userId];
      if (!user) continue;
      const payout = Math.round((stake / winningTotal) * distributablePool);
      const newStreak = (user.currentStreak != null ? user.currentStreak : 0) + 1;
      const multiplier = newStreak >= c.STREAK_MIN ? c.STREAK_MULTIPLIER : 1.0;
      const multipliedPayout = Math.round(payout * multiplier);
      const toSpendable = Math.round(multipliedPayout * (1 - c.STASH_PAYOUT_RATIO));
      const toStash = multipliedPayout - toSpendable;
      updates[`profile/${userId}/pegCount`] = increment(toSpendable);
      updates[`profile/${userId}/stashCount`] = increment(toStash);
      // Katılım skoru: kazanan taraftaki payına göre (eski istemci kodundaki formül).
      updates[`profile/${userId}/rank`] = increment(Math.round((stake / winningTotal) * 100) + 3);
      updates[`profile/${userId}/currentStreak`] = newStreak;
      updates[`profile/${userId}/lastStreakUpdatedAt`] = nowIso;
      paidOut += multipliedPayout;
      addXp(userId, c.XP_CORRECT_PREDICTION);
    }
  }

  for (const el of losingList) {
    const userId = entryUserId(el);
    // Her iki tarafta da görünen kullanıcı (olmamalı) kazanan güncellemesini korur.
    if (!userId || winnerStakes.has(userId)) continue;
    updates[`profile/${userId}/currentStreak`] = 0;
    updates[`profile/${userId}/lastStreakUpdatedAt`] = nowIso;
  }

  const creatorId = entryUserId(toldya.userId);
  if (creatorId && profiles[creatorId]) {
    updates[`profile/${creatorId}/predictorScore`] = increment(1);
    addXp(creatorId, c.XP_CREATOR_RESOLVED);
  }

  updates[`toldya/${key}/distributionDone`] = true;
  return { updates, xpAwards, totalPool, distributablePool, paidOut };
}

/** computeDistribution'ın ihtiyaç duyduğu profillerin id listesi. */
function involvedUserIds(toldya) {
  const ids = new Set();
  for (const el of [...(toldya.likeList || []), ...(toldya.unlikeList || [])]) {
    const uid = entryUserId(el);
    if (uid) ids.add(uid);
  }
  const creatorId = entryUserId(toldya.userId);
  if (creatorId) ids.add(creatorId);
  return [...ids];
}

module.exports = { computeDistribution, involvedUserIds, sumPeg, serverIncrement, DEFAULTS };
