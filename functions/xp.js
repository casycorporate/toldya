/**
 * XP kazanımı. XP rütbe rozetini (Çaylak/Tahminci/Usta) ve haftalık ligdeki sırayı belirler.
 * Değerler tek yerde; değiştirmek için yalnızca XP_RULES'u düzenlemek yeterli.
 */

const XP_RULES = {
  PARTICIPATE: 10, // bir tahmine ilk kez katılım
  CORRECT_PREDICTION: 25, // sonuçlanan tahminde doğru taraf
  CREATOR_RESOLVED: 5, // açtığı tahmin sonuçlandı
};

/**
 * Bir kullanıcıya XP ekleyen RTDB update girdilerini üretir.
 * Toplam XP ve haftalık XP profile yazılır; kullanıcı bu haftanın bir lig grubundaysa
 * grup tablosundaki puanı da artırılır (sıralama ve terfi/düşme buna göre).
 *
 * @param {object} params
 * @param {string} params.userId
 * @param {object|undefined} params.profile   leagueWeekId, leagueGroupId okunur
 * @param {number} params.amount
 * @param {string|null} params.currentWeekId  leagues/config/currentWeekId
 * @param {(n:number)=>any} params.increment  admin.database.ServerValue.increment
 * @returns {object} path -> value
 */
function xpUpdates({ userId, profile, amount, currentWeekId, increment }) {
  if (!userId || !amount || amount <= 0) return {};
  const out = {
    [`profile/${userId}/xp`]: increment(amount),
    [`profile/${userId}/weeklyXp`]: increment(amount),
  };
  const groupId = profile && profile.leagueGroupId != null ? String(profile.leagueGroupId) : "";
  if (currentWeekId && groupId && profile.leagueWeekId === currentWeekId) {
    out[`leagues/weeks/${currentWeekId}/groups/${groupId}/${userId}`] = increment(amount);
  }
  return out;
}

/** Birden fazla {userId: amount} ödülünü birleştirip update girdilerine çevirir. */
function xpUpdatesForAwards({ awards, profiles, currentWeekId, increment }) {
  const out = {};
  for (const [userId, amount] of Object.entries(awards)) {
    Object.assign(out, xpUpdates({ userId, profile: profiles[userId], amount, currentWeekId, increment }));
  }
  return out;
}

module.exports = { XP_RULES, xpUpdates, xpUpdatesForAwards };
