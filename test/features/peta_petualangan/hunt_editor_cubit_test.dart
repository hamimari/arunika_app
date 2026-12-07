import 'dart:io';

import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/hunt_editor_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/domain/clue_filter.dart';
import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'hunt_server.dart';
import 'ui_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PpDb db;
  late MapStore store;
  late MapSync sync;
  late HuntServer backend;
  late HuntRepository hunts;
  late ServerParentGate gate;
  late FakeRecorder recorder;
  late FakeAudio audio;
  late FakeTts tts;
  late Directory media;
  late ClueFilter filter;
  late String Function() ids;
  final opened = <HuntEditorCubit>[];

  Future<String?> ask() async => 'gate';

  setUpAll(() async => filter = await ClueFilter.load());

  setUp(() async {
    db = memoryDb();
    final maps = localMaps(db);
    store = maps.store;
    sync = maps.sync;
    final doc = templateDoc('rumah_halaman');
    await store.saveSynced(mapId, doc: doc, base: doc, rev: 3, dirty: false);
    backend = HuntServer();
    gate = openGate();
    media = tempDir();
    hunts = HuntRepository(
      api: backend.server.api(),
      db: db,
      gate: gate,
      mediaRoot: () async => media,
    );
    recorder = FakeRecorder();
    audio = FakeAudio();
    tts = FakeTts();
    var n = 100;
    ids = () => uuid(n++);
  });

  tearDown(() async {
    for (final cubit in opened) {
      await cubit.close();
    }
    opened.clear();
    sync.dispose();
    await db.close();
    media.deleteSync(recursive: true);
  });

  Future<HuntEditorCubit> open({
    PpFamily family = premiumFamily,
    bool roleSwap = false,
    String? huntId,
  }) async {
    final cubit = HuntEditorCubit(
      mapId: mapId,
      huntId: huntId,
      roleSwap: roleSwap,
      store: store,
      sync: sync,
      hunts: hunts,
      packs: FakePacks(db),
      api: backend.server.api(),
      families: FakeFamilies(family),
      gate: gate,
      recorder: recorder,
      audio: audio,
      tts: tts,
      filter: () async => filter,
      newId: ids,
    );
    opened.add(cubit);
    await cubit.load(ask);
    return cubit;
  }

  /// Safe cells: the living room and the yard.
  Future<void> pin(HuntEditorCubit c, String layer, int x, int y) async {
    c.setLayer(layer);
    await c.tapCell(x, y);
  }

  test('creates a hunt on the server when opened', () async {
    final c = await open();
    expect(c.state.hunt!.createdBy, 'parent');
    expect(c.state.layerId, 'dalam');
    expect(backend.server.lines, contains('POST /pp/maps/$mapId/hunts'));
  });

  test('list shows DALAM · ROOM', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 3);
    await pin(c, 'dalam', 2, 14);
    await pin(c, 'luar', 2, 15);
    expect(c.state.clues.map(c.state.placeOf), [
      'DALAM · KAMAR',
      'DALAM · RUANG KELUARGA',
      'LUAR · HALAMAN',
    ]);
  });

  test('last pin is treasure', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 3);
    expect(c.state.clues.single.isTreasure, isTrue);
    await pin(c, 'dalam', 2, 14);
    await pin(c, 'luar', 2, 15);
    expect(c.state.clues.map((k) => k.isTreasure), [false, false, true]);
    expect(c.state.clues.map((k) => k.position), [1, 2, 3]);
    c.remove(2);
    expect(c.state.clues.map((k) => k.isTreasure), [false, true]);
  });

  test('suggests 3 riddles for anchor', () async {
    final c = await open();
    // Next to the bed.
    await pin(c, 'dalam', 2, 1);
    expect(c.state.anchorOf(c.state.selectedClue!)!.id, 'kasur');
    expect(c.state.riddles, hasLength(3));
    final call = backend.server.calls.lastWhere((k) => k.path == '/pp/riddles');
    expect(call.method, 'GET');

    c.pickRiddle(c.state.riddles[1]);
    expect(c.state.selectedClue!.riddleId, uuid(902));
    expect(c.state.selectedClue!.body, 'Teka-teki 2');
  });

  test('only riddle kind', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 3);
    await pin(c, 'dalam', 2, 14);
    await c.save(ask);
    final sent = backend.server.calls.lastWhere((k) => k.method == 'PUT');
    expect([for (final k in sent.json['clues'] as List) (k as Map)['kind']], [
      'riddle',
      'riddle',
    ]);
  });

  test('refuses pin near kompor with reason', () async {
    final c = await open();
    await pin(c, 'dalam', 12, 2);
    expect(c.state.clues, isEmpty);
    expect(c.state.message, 'Dekat kompor: petunjuk tidak boleh di sini.');
    // Far from the stove but still in the kitchen.
    await pin(c, 'dalam', 11, 5);
    expect(c.state.message, 'Di Dapur: petunjuk tidak boleh di sini.');
    await pin(c, 'dalam', 2, 14);
    expect(c.state.message, isNull);
    await pin(c, 'luar', 10, 4);
    expect(c.state.message, 'Dekat kolam: petunjuk tidak boleh di sini.');
    expect(c.state.clues, hasLength(1));
  });

  test('moving a pin keeps its words and checks the new place', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    c.setText('Di tempat duduk');
    c.startMove(0);
    await c.tapCell(12, 2);
    expect(c.state.clues.single.x, 2);
    expect(c.state.moving, 0);
    await c.tapCell(3, 14);
    expect((c.state.clues.single.x, c.state.clues.single.text), (
      3,
      'Di tempat duduk',
    ));
    expect(c.state.moving, isNull);
  });

  test('free hunts stop at 3 clues and the treasure', () async {
    final c = await open(family: freeFamily);
    for (final x in [1, 2, 3, 4]) {
      await pin(c, 'dalam', x, 14);
    }
    await pin(c, 'dalam', 5, 14);
    expect(c.state.clues, hasLength(4));
    expect(c.state.premiumNeeded, isTrue);
    expect(c.state.message, 'Perburuan gratis berisi maksimal 3 petunjuk.');
    c.premiumOffered();
    expect(c.state.premiumNeeded, isFalse);
  });

  test('typed clue read by tts', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    await pin(c, 'luar', 2, 15);
    c.setText('Cari yang harum');
    await c.listen(c.state.clues[1]);
    expect(tts.spoken, [
      'Sekarang keluar lewat pintu depan! Cari yang harum',
    ]);
    expect(audio.played, isEmpty);
    c.setText('x' * 250);
    expect(c.state.selectedClue!.text, hasLength(200));
  });

  test('record 30 s auto-stop', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    c.setText('Cari bantal');
    fakeAsync((async) {
      c.startRecording(ask);
      async.flushMicrotasks();
      expect(c.state.recording, isTrue);
      async.elapse(const Duration(seconds: 29));
      expect(c.state.recordSeconds, 29);
      expect(c.state.recording, isTrue);
      expect(recorder.stops, 0);
      async.elapse(const Duration(seconds: 1));
      expect(c.state.recording, isFalse);
      expect(recorder.stops, 1);
    });
  });

  test('a recording is uploaded after the clue is saved', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    c.setText('Cari bantal');
    await c.startRecording(ask);
    await c.stopRecording();
    final lines = backend.server.lines;
    final clueId = c.state.clues.single.id;
    expect(
      lines.indexOf('POST /pp/clues/$clueId/voice'),
      greaterThan(lines.indexWhere((l) => l.startsWith('PUT '))),
    );
    expect(c.state.clues.single.hasVoice, isTrue);
    // The parent's voice wins over text to speech.
    await c.listen(c.state.clues.single);
    expect(audio.played.single, startsWith('file:'));
    expect(tts.spoken, isEmpty);

    await c.select(0);
    await c.deleteVoice(ask);
    expect(c.state.clues.single.hasVoice, isFalse);
    expect(lines.length, lessThan(backend.server.lines.length));
  });

  test('a refused recording and a refused microphone say why', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    recorder.allowed = false;
    await c.startRecording(ask);
    expect(c.state.message, 'Izinkan mikrofon untuk merekam.');
    recorder.allowed = true;
    backend.override = (k) => k.path.endsWith('/voice')
        ? Reply.error(422, 'VOICE_INVALID')
        : null;
    await c.startRecording(ask);
    await c.stopRecording();
    expect(c.state.message, 'Rekaman belum bisa dipakai. Coba rekam lagi.');
  });

  test('role swap never records and locks the checklist', () async {
    final c = await open(roleSwap: true);
    expect(c.state.hunt!.createdBy, 'child');
    expect(gate.cachedToken, isNull);
    await pin(c, 'dalam', 2, 14);
    await c.startRecording(ask);
    expect(recorder.starts, 0);
    c.tick(0);
    expect(c.state.hunt!.checklist.reachable, isFalse);
    await c.unlockChecklist(() async => null);
    expect(c.state.checklistLocked, isTrue);
    await c.unlockChecklist(ask);
    c.tick(0);
    expect(c.state.hunt!.checklist.reachable, isTrue);
  });

  test('ready after 4 ticks', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    c.setText('Satu');
    await pin(c, 'dalam', 3, 14);
    c.setText('Dua');
    await pin(c, 'dalam', 4, 14);
    c.setText('Tiga');
    for (var i = 0; i < 3; i++) {
      c.tick(i);
    }
    expect(c.state.canMakeReady, isFalse);
    await c.makeReady(ask);
    expect(backend.server.lines.where((l) => l.endsWith('/ready')), isEmpty);
    c.tick(3);
    await c.makeReady(ask);
    expect(c.state.done, isTrue);
    expect(c.state.hunt!.isReady, isTrue);
  });

  test('server problems are shown in words', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    for (var i = 0; i < 4; i++) {
      c.tick(i);
    }
    backend.override = (k) => k.path.endsWith('/ready')
        ? Reply.error(422, 'HUNT_INVALID', {
            'problems': [
              {'code': 'PREMIUM_REQUIRED'},
            ],
          })
        : null;
    await c.makeReady(ask);
    expect(c.state.done, isFalse);
    expect(c.state.premiumNeeded, isTrue);
    expect(c.state.message, isNotEmpty);
  });

  test('an edit from another phone asks which copy to keep', () async {
    final c = await open();
    await pin(c, 'dalam', 2, 14);
    final server = c.state.hunt!.copyWith(title: 'Dari HP lain', rev: 9);
    backend.override = (k) => k.method == 'PUT'
        ? Reply.error(409, 'REV_CONFLICT', {'server': server.toJson()})
        : null;
    await c.save(ask);
    expect(c.state.conflict!.title, 'Dari HP lain');
    await c.resolveConflict(useServer: false);
    expect((c.state.hunt!.rev, c.state.clues.length), (9, 1));
    await c.save(ask);
    await c.resolveConflict(useServer: true);
    expect(c.state.hunt!.title, 'Dari HP lain');
    expect(c.state.conflict, isNull);
  });

  test('offline edits stay as a draft on the phone', () async {
    backend.server.offline = true;
    final c = await open();
    expect(c.state.offline, isTrue);
    await pin(c, 'dalam', 2, 14);
    c.setText('Draf');
    await c.save(ask);
    expect(c.state.message, 'Perlu internet untuk menyimpan perburuan');
    final local = await hunts.get(c.state.hunt!.id);
    expect(local!.dirty, isTrue);
    expect(local.hunt.clues.single.text, 'Draf');

    // Back online, the draft is created then saved.
    backend.server.offline = false;
    await c.save(ask);
    expect(c.state.hunt!.clues.single.text, 'Draf');
    expect(c.state.message, 'Tersimpan.');
  });

  test('premium ideas place pins, locked ones offer Premium', () async {
    backend.ideas.addAll([
      {
        'id': uuid(801),
        'name': 'Tidur nyenyak',
        'steps': [
          {'component_id': 'kasur', 'layer': 'dalam'},
          {'component_id': 'sofa', 'layer': 'dalam'},
        ],
      },
      {'id': uuid(802), 'name': 'Terkunci', 'steps': [], 'locked': true},
    ]);
    final c = await open();
    c.applyIdeaToMap(c.state.ideas[1]);
    expect(c.state.premiumNeeded, isTrue);
    c.applyIdeaToMap(c.state.ideas.first);
    expect(c.state.clues, hasLength(2));
    expect(c.state.clues.last.isTreasure, isTrue);
  });

  test('a map that is gone is reported', () async {
    await store.remove(mapId);
    final c = await open();
    expect(c.state.missing, isTrue);
    expect(c.state.hunt, isNull);
  });

  test('an existing hunt is fetched', () async {
    backend.hunt = const Hunt(
      id: huntId,
      mapId: mapId,
      title: 'Lama',
    ).toJson();
    final c = await open(huntId: huntId);
    expect(c.state.hunt!.title, 'Lama');
  });
}
