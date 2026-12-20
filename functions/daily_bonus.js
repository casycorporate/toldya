/**
 * Günlük bonus gün hesabı.
 *
 * "Gün" Türkiye saatine (UTC+3, 2016'dan beri yaz saati uygulaması yok) göre sayılır:
 * yeni gün Türkiye'de gece 00:00'da başlar. İstemcideki lib/helper/daily_bonus.dart
 * aynı kuralı kullanır; ikisi farklı olursa buton açık görünür ama sunucu reddeder.
 */
const BONUS_DAY_UTC_OFFSET_HOURS = 3;

/** Verilen anın bonus günü, "YYYY-MM-DD" (Türkiye saatine göre). Geçersizse null. */
function bonusDayKey(date) {
  const ms = date instanceof Date ? date.getTime() : new Date(date).getTime();
  if (!Number.isFinite(ms)) return null;
  return new Date(ms + BONUS_DAY_UTC_OFFSET_HOURS * 3600 * 1000).toISOString().slice(0, 10);
}

/** Son alım zamanına (ISO string) göre şu an bonus alınabilir mi? */
function canClaimDailyBonus(lastDailyClaimAt, now = new Date()) {
  if (!lastDailyClaimAt) return true;
  const last = bonusDayKey(lastDailyClaimAt);
  if (!last) return true;
  return last !== bonusDayKey(now);
}

/**
 * RTDB transaction'ı için saf güncelleme fonksiyonu. Profil yoksa veya bugün zaten
 * alınmışsa profili değiştirmeden döner; sonucu `outcome.status` ile bildirir.
 */
function applyDailyBonus(profile, now, amount, outcome) {
  if (profile === null || typeof profile !== "object") {
    outcome.status = "not_found";
    // Admin SDK ilk denemede önbellek olmadığı için null verebilir; null döndürmek
    // sunucuda veri varsa çakışma sayılır ve gerçek veriyle yeniden denenir.
    return profile;
  }
  if (!canClaimDailyBonus(profile.lastDailyClaimAt, now)) {
    outcome.status = "already_claimed";
    return; // undefined: transaction iptal, yazma yok
  }
  const newBalance = (Number(profile.pegCount) || 0) + amount;
  outcome.status = "ok";
  outcome.newBalance = newBalance;
  return { ...profile, pegCount: newBalance, lastDailyClaimAt: now.toISOString() };
}

module.exports = {
  BONUS_DAY_UTC_OFFSET_HOURS,
  bonusDayKey,
  canClaimDailyBonus,
  applyDailyBonus,
};
