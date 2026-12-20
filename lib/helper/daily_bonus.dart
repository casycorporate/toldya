/// Günlük bonus gün hesabı (functions/daily_bonus.js ile aynı kural).
///
/// "Gün" Türkiye saatine (UTC+3, yaz saati yok) göre sayılır: yeni gün Türkiye'de
/// gece 00:00'da başlar. Sunucu da böyle saydığı için buton yalnızca sunucunun
/// kabul edeceği zaman açık görünür.
const int kBonusDayUtcOffsetHours = 3;

/// [t] anının bonus günü, "YYYY-MM-DD".
String bonusDayKey(DateTime t) {
  final d = t.toUtc().add(const Duration(hours: kBonusDayUtcOffsetHours));
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Son alım zamanına (ISO string) göre [now] anında bonus alınabilir mi?
bool canClaimDailyBonusAt(String? lastDailyClaimAt, DateTime now) {
  if (lastDailyClaimAt == null || lastDailyClaimAt.isEmpty) return true;
  final last = DateTime.tryParse(lastDailyClaimAt);
  if (last == null) return true;
  return bonusDayKey(last) != bonusDayKey(now);
}
