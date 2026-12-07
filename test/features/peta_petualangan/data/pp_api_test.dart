import 'package:arunika_app/features/peta_petualangan/data/pp_api.dart';
import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

const _share = {
  'id': shareId,
  'hunt_id': huntId,
  'status': 'active',
  'code': '482913',
  'code_expires_at': '2026-12-09T10:00:00Z',
  'access_until': '2026-12-15T10:00:00Z',
  'open_holds': 0,
  'members': [
    {'id': 'm1', 'label': 'Keluarga Nadia', 'status': 'approved', 'plays': 1},
  ],
};

const _guest = {
  'share_id': shareId,
  'member_id': 'm1',
  'status': 'requested',
  'preview': {'title': 'Harta', 'from': 'hamiz', 'clue_count': 4},
};

Reply _route(Call call) {
  final p = call.path;
  return switch (call.line) {
    'GET /pp/templates' => Reply.data([
      {'id': 'sekolah', 'name': 'Sekolah', 'premium': true, 'locked': true},
    ]),
    'GET /pp/ideas' => Reply.data([
      {
        'id': 'i1',
        'name': 'Ulang tahun',
        'steps': [
          {'component_id': 'kasur', 'layer': 'dalam'},
        ],
        'locked': true,
      },
    ]),
    'GET /pp/riddles' => Reply.data([
      {'id': 'r1', 'component_id': 'kasur', 'text': 'Cari!'},
    ]),
    'GET /pp/trophies' => Reply.data([
      {'play_id': 'p', 'title': 'Harta', 'finished_at': '2026-12-08T10:00:00Z'},
    ]),
    'GET /pp/shares' => Reply.data([_share]),
    'GET /pp/shares/received' => Reply.data([_guest]),
    'GET /pp/family-links' => Reply.data([
      {'id': 'l1', 'label': 'Keluarga Nadia'},
    ]),
    'POST /pp/shares/lookup' => Reply.data({
      'lookup_token': 'lt',
      'preview': _guest['preview'],
    }),
    'POST /pp/shares/join' => Reply.data(_guest, 202),
    _ when p.endsWith('/accept') => Reply.data(_guest),
    _ when p.endsWith('/code') => Reply.data({
      'code': '730264',
      'code_expires_at': '2026-12-09T10:00:00Z',
    }, 201),
    _ when p.endsWith('/shares') || p == '/pp/shares/$shareId' =>
      call.method == 'DELETE' ? const Reply(204) : Reply.data(_share),
    _ => const Reply(204),
  };
}

void main() {
  late FakeServer server;
  late PpApi api;

  setUp(() {
    server = FakeServer(_route);
    api = server.api();
  });

  test('reads the library lists', () async {
    expect((await api.templates()).single.locked, isTrue);
    expect((await api.ideas()).single.steps.single.componentId, 'kasur');
    expect((await api.riddles('kasur', age: 4)).single.text, 'Cari!');
    expect((await api.trophies()).single.title, 'Harta');
  });

  test('walks the sharing routes with the gate header', () async {
    final share = await api.createShare(
      huntId,
      showNickname: false,
      gate: 'g',
    );
    expect(share.code, '482913');
    expect(share.members.single.plays, 1);
    expect(share.live, isTrue);
    expect((await api.shares()).single.id, shareId);
    expect((await api.share(shareId)).huntId, huntId);
    expect((await api.newCode(shareId, 'g')).$1, '730264');
    await api.invite(shareId, 'l1', 'g');
    await api.decideMember(shareId, 'm1', approve: true, gate: 'g');
    await api.decideMember(shareId, 'm1', approve: false, gate: 'g');
    await api.revokeShare(shareId, 'g');
    expect((await api.lookup('482913', 'g')).lookupToken, 'lt');
    expect((await api.join('lt', 'Keluarga A', 'g')).status, 'requested');
    expect((await api.received()).single.preview.from, 'hamiz');
    await api.accept(shareId, 'Keluarga A', 'g');
    await api.leave(shareId);
    expect((await api.familyLinks()).single.label, 'Keluarga Nadia');
    await api.deleteFamilyLink('l1', 'g');

    final writes = server.calls.where(
      (c) => c.method != 'GET' && !c.path.endsWith('/leave'),
    );
    for (final call in writes) {
      expect(call.headers['X-Parent-Gate'], 'g', reason: call.line);
    }
    expect(
      server.lines,
      containsAll([
        'POST /pp/shares/$shareId/members/m1/approve',
        'POST /pp/shares/$shareId/members/m1/decline',
        'DELETE /pp/family-links/l1',
      ]),
    );
  });

  test('maps errors to codes', () async {
    server.handle = (_) =>
        Reply.error(429, 'CODE_LOCKED', {'retry_after_s': 120});
    await expectLater(
      api.lookup('000000', 'g'),
      throwsA(
        isA<PpApiError>()
            .having((e) => e.code, 'code', 'CODE_LOCKED')
            .having((e) => e.retryAfterSeconds, 'retry', 120)
            .having((e) => e.transient, 'transient', true),
      ),
    );
    server.handle = (_) => const Reply(500);
    await expectLater(
      api.getHunt(huntId),
      throwsA(isA<PpApiError>().having((e) => e.code, 'code', 'HTTP_500')),
    );
    server.offline = true;
    await expectLater(
      api.getHunt(huntId),
      throwsA(isA<PpApiError>().having((e) => e.offline, 'offline', true)),
    );
  });

  test('an error never carries what was typed', () async {
    server.handle = (_) => Reply.error(422, 'LABEL_FLAGGED');
    try {
      await api.join('lt', 'Rumah Budi 0812', 'g');
      fail('expected a refusal');
    } on PpApiError catch (e) {
      expect(e.toString(), 'PpApiError(LABEL_FLAGGED, 422)');
    }
  });

  test('downloads only over HTTPS or from the development API', () async {
    server.handle = (_) => const Reply(200, <int>[1, 2, 3]);
    expect(await api.download('https://media.test/a.zip'), [1, 2, 3]);
    for (final url in [
      'http://media.test/a.zip',
      'file:///etc/passwd',
      'javascript:alert(1)',
      '/pp/media/t',
    ]) {
      expect(() => api.download(url), throwsA(isA<PpApiError>()), reason: url);
    }
    expect(
      PpApi(baseUrl: 'http://10.0.2.2:8080').allowedDownload(
        'http://10.0.2.2:8080/pp/media/t',
      ),
      isTrue,
    );
    expect(
      PpApi(baseUrl: 'http://10.0.2.2:8080').allowedDownload(
        'http://10.0.2.2:9999/x',
      ),
      isFalse,
    );
    await expectLater(
      api.download('https://media.test/a.zip', max: 2),
      throwsA(isA<PpApiError>().having((e) => e.code, 'code', 'TOO_LARGE')),
    );
  });

  test('sends only client fields of a hunt', () async {
    server.handle = (_) => Reply.data({
      'hunt': const Hunt(id: huntId, mapId: mapId, title: 't').toJson(),
    });
    await api.saveHunt(const Hunt(id: huntId, mapId: mapId, title: 't'), 'g');
    expect(server.calls.single.json.keys, [
      'title',
      'map_rev',
      'checklist',
      'clues',
    ]);
  });
}
