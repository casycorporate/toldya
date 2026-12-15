import 'package:flutter_test/flutter_test.dart';
import 'package:toldya/model/league.dart';

List<LeagueEntry> _group(int n) => List.generate(
    n, (i) => LeagueEntry(userId: 'u$i', xpSnapshot: (n - i) * 10));

void main() {
  test('ilk 5 yükselme bölgesinde', () {
    final s = LeagueStanding.of(_group(30), 'u4')!;
    expect(s.rank, 5);
    expect(s.zone, LeagueZone.promotion);
    expect(s.xpToPromotion, 0);
  });

  test('26. ve sonrası düşme bölgesinde', () {
    expect(LeagueStanding.of(_group(30), 'u25')!.zone, LeagueZone.demotion);
    expect(LeagueStanding.of(_group(30), 'u24')!.zone, LeagueZone.safe);
  });

  test('yükselmeye kalan XP, 5. sıradakini geçmek için gereken miktar', () {
    // 30 kişi: u4 = 260 XP, u9 = 210 XP
    expect(LeagueStanding.of(_group(30), 'u9')!.xpToPromotion, 51);
  });

  test('eşit XP durumunda da en az 1 XP gösterir', () {
    final entries = [
      for (var i = 0; i < 7; i++) LeagueEntry(userId: 'u$i', xpSnapshot: 0),
    ];
    final s = LeagueStanding.of(entries, 'u6')!;
    expect(s.zone, LeagueZone.safe);
    expect(s.xpToPromotion, 1);
  });

  test('gruptaki kullanıcı yoksa null', () {
    expect(LeagueStanding.of(_group(3), 'yok'), isNull);
  });
}
