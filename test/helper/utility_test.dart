import 'package:intl/date_symbol_data_local.dart';
import 'package:toldya/helper/utility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group("Check Date time", () {
    test('getChatTime Türkçe kısa süreler', () {
      var date = DateTime.now().toUtc();
      expect(getChatTime(date.add(const Duration(seconds: 2)).toString()),
          isNot('şimdi')); // gelecek tarih saat olarak gösterilir
      expect(getChatTime(date.add(const Duration(seconds: -8)).toString()), "8 sn");
      expect(getChatTime(date.add(const Duration(minutes: -8)).toString()), "8 dk");
      expect(getChatTime(date.add(const Duration(hours: -8)).toString()), "8 s");
      expect(getChatTime(date.add(const Duration(days: -1)).toString()), "1g");
      expect(getChatTime("2020-03-19T14:12:46.286410"), "19 Mar 2020");
      expect(getChatTime(""), "");
    });

    test('Check Social Links', () {
      expect(getSocialLinks("google.com"), "https://www.google.com");
      expect(getSocialLinks("www.google.com"), "https://www.google.com");
      expect(getSocialLinks("http://www.google.com"), "http://www.google.com");
      expect(getSocialLinks("https://www.google.com"), "https://www.google.com");
    });

    test("Validate Email", () {
      final email1 = validateEmal("test@gmail.com");
      expect(true, email1);

      final email2 = validateEmal("test@gmail.com.com");
      expect(true, email2);

      final email3 = validateEmal("test@gmailcom");
      expect(false, email3);

      final email4 = validateEmal("testgmail.com");
      expect(false, email4);

      final email5 = validateEmal("@testgmail.com");
      expect(false, email5);
    });
  });
}
