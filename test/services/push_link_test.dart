import 'package:arunika_app/services/push_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  momenLinkTests();
  ppLinkTests();
  test('parses a dongeng link', () {
    final link = PushLink.fromData({'link_type': 'dongeng', 'link_id': 'd-1'});
    expect(link.type, PushLinkType.dongeng);
    expect(link.id, 'd-1');
  });

  test('parses an AR card link', () {
    final link = PushLink.fromData({
      'link_type': 'ar_card',
      'link_id': 'card-1',
    });
    expect(link.type, PushLinkType.arCard);
  });

  test('missing id, none, or unknown type yields no link', () {
    expect(
      PushLink.fromData({'link_type': 'dongeng', 'link_id': ''}).isNone,
      isTrue,
    );
    expect(
      PushLink.fromData({'link_type': 'none', 'link_id': ''}).isNone,
      isTrue,
    );
    expect(
      PushLink.fromData({'link_type': 'badge', 'link_id': 'x'}).isNone,
      isTrue,
    );
    expect(PushLink.fromData({}).isNone, isTrue);
  });
}

void momenLinkTests() {
  test('parses a momen link with its target', () {
    final link = PushLink.fromData({
      'link_type': 'momen',
      'link_id': 'c-1',
      'target': 'letters',
    });
    expect(link.type, PushLinkType.momen);
    expect(link.target, 'letters');
    expect(
      PushLink.fromData({'link_type': 'momen', 'link_id': 'c-1'}).target,
      'timeline',
    );
  });
}

void ppLinkTests() {
  const id = '33333333-3333-4333-8333-333333333333';

  test('parses the Peta Petualangan targets', () {
    for (final target in ['share', 'received', 'hunt']) {
      final link = PushLink.fromData({
        'link_type': 'pp',
        'target': target,
        'link_id': id,
        'notification_id': 'n-1',
      });
      expect(link.type, PushLinkType.pp);
      expect((link.target, link.id, link.notificationId), (target, id, 'n-1'));
    }
  });

  test('the silent pack message needs no id', () {
    final link = PushLink.fromData({
      'link_type': 'pp',
      'target': 'pack',
      'version': '5',
    });
    expect(link.type, PushLinkType.pp);
    expect(link.target, 'pack');
  });

  test('refuses unknown pp targets and ids that are not ids', () {
    for (final data in [
      {'link_type': 'pp', 'target': 'share', 'link_id': '../../maps'},
      {'link_type': 'pp', 'target': 'hunt', 'link_id': ''},
      {'link_type': 'pp', 'target': 'admin', 'link_id': id},
      {'link_type': 'pp', 'link_id': id},
    ]) {
      expect(PushLink.fromData(data).isNone, isTrue, reason: '$data');
    }
  });
}
