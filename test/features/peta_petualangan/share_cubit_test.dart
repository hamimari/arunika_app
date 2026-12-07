import 'dart:io';

import 'package:arunika_app/features/peta_petualangan/bloc/share_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/domain/clue_filter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'ready_hunt.dart';
import 'share_server.dart';
import 'ui_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PpDb db;
  late ShareServer backend;
  late HuntRepository hunts;
  late Directory media;
  late ClueFilter filter;

  Future<String?> ask() async => 'gate';

  setUpAll(() async => filter = await ClueFilter.load());

  setUp(() async {
    db = memoryDb();
    media = tempDir();
    backend = ShareServer();
    hunts = HuntRepository(
      api: backend.server.api(),
      db: db,
      gate: openGate(),
      mediaRoot: () async => media,
    );
    await hunts.put(readyHunt());
  });

  tearDown(() async {
    await db.close();
    media.deleteSync(recursive: true);
  });

  Future<ShareCubit> open() async {
    final cubit = ShareCubit(
      huntId: huntId,
      api: backend.server.api(),
      hunts: hunts,
      families: FakeFamilies(),
      gate: openGate(),
      filter: () async => filter,
    );
    addTearDown(cubit.close);
    await cubit.load();
    return cubit;
  }

  test('create sends the nickname only when switched on', () async {
    final c = await open();
    await c.create(ask);
    expect(c.state.code, '482913');
    final first = backend.server.calls.lastWhere((k) => k.method == 'POST');
    expect(first.json, {'show_nickname': true, 'nickname': 'Hamiz'});
    expect(first.headers['X-Parent-Gate'], isNotNull);

    c.setShowNickname(false);
    await c.create(ask);
    final second = backend.server.calls.lastWhere((k) => k.method == 'POST');
    expect(second.json, {'show_nickname': false, 'nickname': null});
  });

  test('new code', () async {
    final c = await open();
    await c.create(ask);
    await c.newCode(shareId, ask);
    expect(c.state.code, '775533');
    expect(c.state.codeShareId, shareId);
    expect(backend.server.lines, contains('POST /pp/shares/$shareId/code'));
  });

  test('send to linked family', () async {
    backend.links.add({'id': uuid(7), 'label': 'Keluarga Nadia'});
    final c = await open();
    expect(c.state.links.single.label, 'Keluarga Nadia');
    await c.send(c.state.links.single, ask);

    final invite = backend.server.calls.lastWhere(
      (k) => k.path == '/pp/shares/$shareId/invites',
    );
    expect(invite.json, {'link_id': uuid(7)});
    expect(c.state.message, 'Terkirim ke Keluarga Nadia.');

    // The share is reused the second time.
    await c.send(c.state.links.single, ask);
    expect(
      backend.server.lines.where((l) => l == 'POST /pp/hunts/$huntId/shares'),
      hasLength(1),
    );
  });

  test('a share held for review is not sent yet', () async {
    backend.status = 'pending_review';
    backend.links.add({'id': uuid(7), 'label': 'Keluarga Nadia'});
    final c = await open();
    await c.send(c.state.links.single, ask);
    expect(c.state.pendingReview, isTrue);
    expect(
      backend.server.lines.where((l) => l.endsWith('/invites')),
      isEmpty,
    );
  });

  test('pre-check reasons', () async {
    final hunt = readyHunt();
    await hunts.put(
      hunt.copyWith(
        clues: [
          hunt.clues[0].copyWith(text: 'Telepon 081234567890'),
          hunt.clues[1].copyWith(text: 'Jl. Melati no. 12'),
          hunt.clues[2],
          hunt.clues[3],
        ],
      ),
    );
    final c = await open();
    expect(c.state.warnings, hasLength(2));
    expect(c.state.warnings.first, startsWith('Petunjuk 1: '));
    expect(c.state.warnings.last, startsWith('Petunjuk 2: '));
    // The warning does not repeat the number or the address.
    expect(c.state.warnings.join(), isNot(contains('0812')));
    expect(c.state.warnings.join(), isNot(contains('Melati')));
  });

  test('approve, decline, revoke and remove a family link', () async {
    backend.links.add({'id': uuid(7), 'label': 'Keluarga Nadia'});
    final c = await open();
    await c.create(ask);
    await c.decide(shareId, uuid(8), approve: true, ask: ask);
    await c.decide(shareId, uuid(9), approve: false, ask: ask);
    await c.removeLink(const PpFamilyLink('link-1', 'x'), ask);
    await c.revoke(shareId, ask);
    expect(
      backend.server.lines,
      containsAll([
        'POST /pp/shares/$shareId/members/${uuid(8)}/approve',
        'POST /pp/shares/$shareId/members/${uuid(9)}/decline',
        'DELETE /pp/family-links/link-1',
        'DELETE /pp/shares/$shareId',
      ]),
    );
    expect(c.state.code, isNull);
  });

  test('refusals are said in words, a closed gate changes nothing', () async {
    final c = await open();
    for (final (code, words) in [
      ('SHARE_LIMIT', 'Perburuan ini sudah dibagikan 3 kali.'),
      ('SHARE_FULL', 'Sudah ada 5 keluarga.'),
      ('RATE_LIMITED', 'Sudah terlalu sering hari ini. Coba lagi besok.'),
      ('HUNT_NOT_READY', 'Perburuan belum siap dimainkan.'),
      ('ALREADY_MEMBER', 'Keluarga ini sudah diundang.'),
      ('FEATURE_DISABLED', 'Main bareng belum tersedia.'),
      ('SOMETHING', 'Belum berhasil. Coba lagi.'),
    ]) {
      backend.refuse = code;
      await c.create(ask);
      expect(c.state.message, words, reason: code);
    }
    backend.refuse = null;
    final before = backend.server.calls.length;
    final closed = ShareCubit(
      huntId: huntId,
      api: backend.server.api(),
      hunts: hunts,
      families: FakeFamilies(),
      gate: openGate()..invalidate(),
      filter: () async => filter,
    );
    addTearDown(closed.close);
    await closed.create(() async => null);
    expect(backend.server.calls.length, before);
    expect(closed.state.busy, isFalse);
  });

  test('a hunt that cannot be found says so', () async {
    await hunts.remove(huntId);
    final c = await open();
    expect(c.state.missing, isTrue);
  });
}
