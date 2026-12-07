import 'fakes.dart';

/// The owner's sharing routes.
class ShareServer {
  final links = <Map<String, dynamic>>[];
  final shares = <Map<String, dynamic>>[];
  String status = 'active';

  /// When set, creating a share is refused with this code.
  String? refuse;

  late final server = FakeServer(_handle);

  Reply _handle(Call c) {
    final path = c.path;
    if (path == '/pp/family-links') return Reply.data(links);
    if (path == '/pp/shares/received') return Reply.data(<Object>[]);
    if (path == '/pp/shares' && c.method == 'GET') return Reply.data(shares);
    if (path.endsWith('/shares') && c.method == 'POST') {
      if (refuse != null) return Reply.error(409, refuse!);
      final share = {
        'id': shareId,
        'hunt_id': path.split('/')[3],
        'status': status,
        'members': <Map<String, dynamic>>[],
      };
      shares
        ..clear()
        ..add(share);
      return Reply.data({
        ...share,
        if (status == 'active') 'code': '482913',
        'code_expires_at': '2026-12-09T10:00:00Z',
      }, 201);
    }
    if (path.endsWith('/code')) {
      return Reply.data({
        'code': '775533',
        'code_expires_at': '2026-12-09T10:00:00Z',
      });
    }
    if (path.startsWith('/pp/hunts/')) {
      return Reply.error(404, 'HUNT_NOT_FOUND');
    }
    return const Reply(204);
  }
}
