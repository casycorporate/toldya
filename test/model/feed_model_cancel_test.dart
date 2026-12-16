import 'package:flutter_test/flutter_test.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/model/feed_model.dart';

void main() {
  test('süre aşımıyla iptal edilen tahmin alanları okunur', () {
    final m = FeedModel.fromJson({
      'key': 't1',
      'statu': 8,
      'cancelledAt': '2026-12-08T18:00:00.000Z',
      'cancelReason': 'unresolved_timeout',
      'refundDone': true,
    });
    expect(m.statu, Statu.statusCancelled);
    expect(m.cancelReason, 'unresolved_timeout');
    expect(m.refundDone, isTrue);
  });

  test('iade henüz yazılmadıysa refundDone false', () {
    final m = FeedModel.fromJson({'key': 't1', 'statu': 8, 'refundDone': false});
    expect(m.refundDone, isFalse);
  });
}
