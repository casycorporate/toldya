import 'package:toldya/helper/utility.dart';

/// K9 / M8: ürün hunisi için tanımlı analytics olayları.
/// Huni: sign_up → prediction_created / stake_placed (ilk tahmin) → share → 7. gün dönüşü.
/// Olaylar yalnızca release derlemede gönderilir (bkz. [logEvent]).
/// İsimler Firebase kurallarına uygun: küçük harf, alt çizgi, en fazla 40 karakter.
class AnalyticsEvents {
  AnalyticsEvents._();

  /// Yeni tahmin açıldı (admin onayına gönderildi).
  static void predictionCreated({required bool hasCriteria}) =>
      logEvent('prediction_created', parameter: {'has_criteria': hasCriteria ? 1 : 0});

  /// Bir tahmine puanla katılım (side: yes|no).
  static void stakePlaced({required bool isYes, required int amount}) =>
      logEvent('stake_placed', parameter: {'side': isYes ? 'yes' : 'no', 'amount': amount});

  /// Paylaşım menüsü açıldı (content: toldya|profile).
  static void shared({required String contentType, required String itemId}) =>
      logEvent('share', parameter: {'content_type': contentType, 'item_id': itemId});

  static void dailyBonusClaimed() => logEvent('daily_bonus_claimed');

  static void disputeSubmitted() => logEvent('dispute_submitted');

  static void leagueCardOpened() => logEvent('league_card_opened');
}
