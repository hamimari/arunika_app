import 'dart:io';

import 'package:arunika_app/features/peta_petualangan/bloc/join_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'ready_hunt.dart';
import 'ui_fakes.dart';

void main() {
  late PpDb db;
  late Directory root;
  late FakeServer server;
  late ShareStore shares;
  var member = 'requested';
  Reply? lookupReply;
  Reply? joinReply;

  Future<String?> ask() async => 'gate';

  setUp(() {
    db = memoryDb();
    root = tempDir();
    member = 'requested';
    lookupReply = null;
    joinReply = null;
    Map<String, dynamic> guest(String status) => {
      'share_id': shareId,
      'member_id': uuid(8),
      'status': status,
      'preview': {'title': 'Harta Karun', 'from': 'teman', 'clue_count': 4},
    };
    server = FakeServer((c) {
      return switch (c.path) {
        '/pp/shares/lookup' =>
          lookupReply ??
              Reply.data({
                'lookup_token': 'tok',
                'preview': {
                  'title': 'Harta Karun',
                  'from': 'hamiz',
                  'clue_count': 4,
                  'map_name': 'Peta',
                },
              }),
        '/pp/shares/join' => joinReply ?? Reply.data(guest('requested')),
        '/pp/shares/received' => Reply.data([
          if (member != 'gone') guest(member),
        ]),
        _ => Reply.data({
          'share_id': shareId,
          'access_until': '2099-01-01T00:00:00Z',
          'snapshot': snapshotOf(readyHunt()),
        }),
      };
    });
    shares = ShareStore(
      db: db,
      secrets: MemorySecrets(),
      mediaRoot: () async => root,
    );
  });

  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  Future<JoinCubit> open() async {
    final cubit = JoinCubit(
      api: server.api(),
      shares: shares,
      families: FakeFamilies(),
      gate: openGate(),
    );
    addTearDown(cubit.close);
    await cubit.load();
    return cubit;
  }

  void type(JoinCubit c, String digits) {
    for (final d in digits.split('')) {
      c.digit(int.parse(d));
    }
  }

  test('lookup, label, waiting, approved', () async {
    final c = await open();
    expect(c.state.familyLabel, 'Keluarga Hamiz');
    type(c, '4829');
    await c.lookup(ask);
    expect(server.calls, isEmpty, reason: 'six digits first');
    type(c, '1399');
    expect(c.state.digits, '482913');
    c.backspace();
    type(c, '3');

    await c.lookup(ask);
    expect(c.state.phase, JoinPhase.preview);
    expect(c.state.preview!.from, 'hamiz');
    expect(server.calls.single.headers['X-Parent-Gate'], isNotNull);

    c.setLabel('  ');
    await c.join(ask);
    expect(c.state.message, 'Isi nama keluarga dulu.');

    c.setLabel('Keluarga Nadia');
    await c.join(ask);
    expect(c.state.phase, JoinPhase.waiting);
    expect(server.calls.last.json, {
      'lookup_token': 'tok',
      'family_label': 'Keluarga Nadia',
    });

    await c.check();
    expect(c.state.phase, JoinPhase.waiting);
    member = 'approved';
    await c.check();
    expect(c.state.phase, JoinPhase.approved);
    expect((await shares.load(shareId))!.snapshot['title'], isNotEmpty);
  });

  test('a declined request says so', () async {
    final c = await open();
    type(c, '482913');
    await c.lookup(ask);
    await c.join(ask);
    member = 'declined';
    await c.check();
    expect(c.state.phase, JoinPhase.declined);
    expect(await shares.ids(), isEmpty);
  });

  test('asks every 5 seconds while waiting', () async {
    fakeAsync((async) {
      // Made inside the fake zone, so its timer and futures run on its clock.
      final c = JoinCubit(
        api: server.api(),
        shares: shares,
        families: FakeFamilies(),
        gate: openGate(),
      );
      c.load();
      async.elapse(const Duration(milliseconds: 10));
      type(c, '482913');
      c.lookup(ask);
      async.elapse(const Duration(milliseconds: 10));
      c.join(ask);
      async.elapse(const Duration(milliseconds: 10));
      expect(c.state.phase, JoinPhase.waiting);
      final before = server.calls.length;
      async.elapse(JoinCubit.pollEvery * 2);
      expect(
        server.calls.skip(before).where((k) => k.path.endsWith('/received')),
        hasLength(2),
      );
      c.close();
      final after = server.calls.length;
      async.elapse(JoinCubit.pollEvery * 3);
      expect(server.calls.length, after);
    });
  });

  test('locked message', () async {
    lookupReply = Reply.error(429, 'CODE_LOCKED', {'retry_after_s': 3600});
    final c = await open();
    type(c, '000000');
    await c.lookup(ask);
    expect(c.state.message, 'Terlalu banyak percobaan. Coba lagi dalam 1 jam.');
    expect(c.state.phase, JoinPhase.code);
  });

  test(
    'a wrong code is cleared, with the same words for every reason',
    () async {
      lookupReply = Reply.error(404, 'CODE_INVALID');
      final c = await open();
      type(c, '000000');
      await c.lookup(ask);
      expect(c.state.digits, isEmpty);
      expect(c.state.message, 'Kode tidak ditemukan atau sudah tidak berlaku');
    },
  );

  test('a flagged family name and offline are said in words', () async {
    final c = await open();
    type(c, '482913');
    await c.lookup(ask);
    joinReply = Reply.error(422, 'LABEL_FLAGGED');
    await c.join(ask);
    expect(c.state.phase, JoinPhase.preview);
    expect(c.state.message, isNotEmpty);
    server.offline = true;
    await c.join(ask);
    expect(c.state.message, 'Perlu internet. Coba lagi nanti.');
  });
}
