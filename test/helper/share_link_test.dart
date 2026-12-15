import 'package:flutter_test/flutter_test.dart';
import 'package:toldya/helper/utility.dart';

void main() {
  group('Utility.buildShareLink', () {
    test('tahmin linki kendi alan adına gider', () {
      expect(Utility.buildShareLink('toldya/abc123').toString(),
          'https://casy-570c4.web.app/toldya/abc123');
    });

    test('profil linki ve baştaki eğik çizgi', () {
      expect(Utility.buildShareLink('/profile/u1').toString(),
          'https://casy-570c4.web.app/profile/u1');
    });

    test('page.link kullanılmaz', () {
      expect(Utility.buildShareLink('toldya/x').host, isNot(contains('page.link')));
    });
  });
}
