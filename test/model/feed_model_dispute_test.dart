import 'package:flutter_test/flutter_test.dart';
import 'package:toldya/model/feed_model.dart';

FeedModel _resolved({String? status, Map? disputes, bool done = false}) => FeedModel.fromJson({
      'userId': 'owner',
      'description': 'x',
      'statu': 2,
      'feedResult': 1,
      'likeList': [
        {'userId': 'a', 'pegCount': 10}
      ],
      'unlikeList': [
        {'userId': 'b', 'pegCount': 10}
      ],
      'disputeWindowEndsAt': '2026-12-16T12:00:00.000Z',
      if (status != null) 'disputeStatus': status,
      if (disputes != null) 'disputes': disputes,
      'distributionDone': done,
    });

void main() {
  final inWindow = DateTime.utc(2026, 12, 16, 11);
  final after = DateTime.utc(2026, 12, 16, 13);

  test('katılımcı pencere açıkken itiraz edebilir', () {
    expect(_resolved().canDispute('b', inWindow), isTrue);
    expect(_resolved().canDispute('a', inWindow), isTrue);
  });

  test('sahibi, katılmayan, süresi geçen ve daha önce itiraz eden edemez', () {
    expect(_resolved().canDispute('owner', inWindow), isFalse);
    expect(_resolved().canDispute('z', inWindow), isFalse);
    expect(_resolved().canDispute('b', after), isFalse);
    expect(_resolved(disputes: {'b': {'reason': 'r'}}).canDispute('b', inWindow), isFalse);
  });

  test('inceleme sonuçlandıysa veya dağıtım yapıldıysa pencere kapalı', () {
    expect(_resolved(status: 'upheld').isDisputeWindowOpen(inWindow), isFalse);
    expect(_resolved(done: true).isDisputeWindowOpen(inWindow), isFalse);
    expect(_resolved(status: 'review').isDisputeWindowOpen(inWindow), isTrue);
  });

  test('itiraz edenler disputes haritasından okunur', () {
    final m = _resolved(disputes: {'a': {}, 'b': {}});
    expect(m.disputedByUserIds, containsAll(['a', 'b']));
  });
}
