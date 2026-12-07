import 'fakes.dart';
import 'ready_hunt.dart';

/// The guest's sharing routes for one hunt of another family.
class ReceivedServer {
  String status = 'approved';
  bool paused = false;
  late final server = FakeServer(_handle);

  Map<String, dynamic> _guest() => {
    'share_id': shareId,
    'member_id': uuid(8),
    'status': status,
    'paused': paused,
    'preview': {
      'title': 'Harta Karun di Rumah',
      'from': 'hamiz',
      'clue_count': 4,
      'map_name': 'Peta dari teman',
    },
  };

  Reply _handle(Call c) {
    final path = c.path;
    if (path == '/pp/shares/lookup') {
      return Reply.data({
        'lookup_token': 'tok',
        'preview': _guest()['preview'],
      });
    }
    if (path == '/pp/shares/join' || path.endsWith('/accept')) {
      return Reply.data(_guest());
    }
    if (path == '/pp/shares/received') return Reply.data([_guest()]);
    if (path.endsWith('/snapshot')) {
      return Reply.data({
        'share_id': shareId,
        'access_until': '2099-01-01T00:00:00Z',
        'snapshot': snapshotOf(readyHunt()),
      });
    }
    if (path == '/pp/maps') return const Reply(200, {'data': <Object>[]});
    if (path == '/pp/trophies') return Reply.data(<Object>[]);
    if (path == '/pp/packs/latest') return Reply.data(null);
    if (path.endsWith('/hunts')) return Reply.data(<Object>[]);
    return Reply.data(<String, Object>{});
  }
}
