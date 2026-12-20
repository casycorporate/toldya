import 'package:flutter_test/flutter_test.dart';
import 'package:toldya/helper/daily_bonus.dart';

void main() {
  test('bonusDayKey Türkiye saatine göre gün verir', () {
    expect(bonusDayKey(DateTime.utc(2026, 12, 20, 21, 30)), '2026-12-21');
    expect(bonusDayKey(DateTime.utc(2026, 12, 20, 20, 59, 59)), '2026-12-20');
  });

  test('Türkiye gece yarısından sonra yeniden alınabilir', () {
    const last = '2026-12-20T10:00:00.000Z';
    expect(canClaimDailyBonusAt(last, DateTime.utc(2026, 12, 20, 20)), isFalse);
    expect(canClaimDailyBonusAt(last, DateTime.utc(2026, 12, 20, 21)), isTrue);
  });

  test('boş veya bozuk değer alınabilir sayılır', () {
    expect(canClaimDailyBonusAt(null, DateTime.now()), isTrue);
    expect(canClaimDailyBonusAt('', DateTime.now()), isTrue);
    expect(canClaimDailyBonusAt('bozuk', DateTime.now()), isTrue);
  });
}
