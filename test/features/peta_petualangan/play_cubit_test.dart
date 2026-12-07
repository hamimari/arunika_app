import 'dart:io';

import 'package:arunika_app/features/peta_petualangan/bloc/play_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/play_queue.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/trophy_sink.dart';
import 'package:arunika_app/features/peta_petualangan/domain/play_machine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'ready_hunt.dart';
import 'ui_fakes.dart';

void main() {
  late PpDb db;
  late FakeServer server;
  late HuntRepository hunts;
  late MapStore maps;
  late PlayQueue queue;
  late LocalTrophySink trophies;
  late FakeAudio audio;
  late FakeTts tts;
  late Directory media;
  late DateTime now;
  var play = 0;
  final opened = <PlayCubit>[];

  setUp(() async {
    db = memoryDb();
    server = FakeServer((_) => Reply.data({}));
    media = tempDir();
    hunts = HuntRepository(
      api: server.api(),
      db: db,
      gate: openGate(),
      mediaRoot: () async => media,
    );
    maps = MapStore(db);
    final doc = templateDoc('rumah_halaman');
    await maps.saveSynced(mapId, doc: doc, base: doc, rev: 1, dirty: false);
    await hunts.put(readyHunt());
    trophies = LocalTrophySink(db);
    queue = PlayQueue(db: db, api: server.api(), trophies: trophies);
    audio = FakeAudio();
    tts = FakeTts();
    now = DateTime(2026, 12, 8, 9);
    play = 0;
  });

  tearDown(() async {
    for (final c in opened) {
      await c.close();
    }
    opened.clear();
    await queue.flush();
    await db.close();
    media.deleteSync(recursive: true);
  });

  Future<PlayCubit> open({bool restart = false, String id = huntId}) async {
    final cubit = PlayCubit(
      source: (family) => loadOwnHunt(
        id,
        hunts: hunts,
        maps: maps,
        packs: FakePacks(db),
        childId: family.childId,
      ),
      db: db,
      plays: queue,
      trophies: trophies,
      families: FakeFamilies(),
      audio: audio,
      tts: tts,
      clock: () => now,
      newId: () => uuid(500 + play++),
    );
    opened.add(cubit);
    await cubit.load(restart: restart);
    return cubit;
  }

  Future<void> find(PlayCubit c) async {
    await c.send(PlayEvent.ketemu);
    await c.send(PlayEvent.benar);
  }

  test('finish queued offline', () async {
    server.offline = true;
    final c = await open();
    await find(c);
    await find(c);
    expect(c.state.play!.phase, PlayPhase.move);
    await c.send(PlayEvent.moveDone);
    await find(c);
    now = now.add(const Duration(minutes: 12));
    await find(c);

    expect(c.state.play!.phase, PlayPhase.done);
    expect(c.state.result!.clues, 3);
    expect(c.state.result!.minutes, 12);
    expect(c.state.result!.trophyNumber, 1);
    expect((await trophies.list()).single.title, 'Harta Karun di Rumah');

    await queue.flush();
    final waiting = await queue.pending();
    expect(waiting.first['type'], 'start');
    expect(waiting.last['type'], 'finish');
    final body = waiting.last['body'] as Map;
    expect((body['found'], body['duration_s'], body['crossed_layers']), (
      4,
      720,
      true,
    ));

    server.offline = false;
    server.calls.clear();
    await queue.flush();
    expect(await queue.pending(), isEmpty);
    expect(server.lines.first, 'POST /pp/hunts/$huntId/plays');
    expect(server.lines.last, 'POST /pp/plays/${uuid(500)}/finish');
  });

  test('cross-door switches the layer and clears the move', () async {
    final c = await open();
    expect(c.state.layerId, 'dalam');
    expect(c.state.layerLabel, '⌂ Di dalam rumah');
    await find(c);
    await find(c);
    expect(c.state.layerId, 'luar');
    expect(c.state.layerLabel, '✿ Di halaman');
    expect(c.state.play!.phase, PlayPhase.move);
    // Nothing found on this side of the door yet.
    expect(c.state.foundCells, isEmpty);
    expect(c.state.avatar, isNull);
  });

  test('the banner passes on after 3 seconds', () async {
    final c = await open();
    await find(c);
    await find(c);
    expect(c.state.play!.phase, PlayPhase.move);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(c.state.play!.phase, PlayPhase.move);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(c.state.play!.phase, PlayPhase.clue);
  });

  test('resume after kill same day', () async {
    final first = await open();
    await find(first);
    await first.send(PlayEvent.ketemu);
    final id = first.state.play!.playId;
    await first.close();
    opened.remove(first);

    now = now.add(const Duration(hours: 5));
    final again = await open();
    expect(again.state.play!.playId, id);
    expect(again.state.play!.i, 2);
    expect(again.state.play!.found, 1);
    // An open confirmation is asked again.
    expect(again.state.play!.phase, PlayPhase.clue);
    await queue.flush();
    expect(server.lines.where((l) => l.endsWith('/plays')), hasLength(1));

    final restarted = await open(restart: true);
    expect(restarted.state.play!.playId, isNot(id));
    expect(restarted.state.play!.i, 1);
  });

  test('restart next day', () async {
    final first = await open();
    await find(first);
    final id = first.state.play!.playId;
    now = DateTime(2026, 12, 9, 7);
    final next = await open();
    expect(next.state.play!.playId, isNot(id));
    expect(next.state.play!.i, 1);
    expect(next.state.play!.found, 0);
  });

  test('move resumes as banner', () async {
    final first = await open();
    await find(first);
    await find(first);
    expect(first.state.play!.phase, PlayPhase.move);
    await first.close();
    opened.remove(first);

    final again = await open();
    expect(again.state.play!.phase, PlayPhase.move);
    expect(again.state.play!.i, 3);
  });

  test('Dengar uses the recording, else reads the clue aloud', () async {
    final c = await open();
    await c.listen();
    expect(tts.spoken.single, 'Tempat kamu tidur');

    final hunt = readyHunt();
    await hunts.put(
      hunt.copyWith(
        clues: [
          hunt.clues.first.copyWith(hasVoice: true),
          ...hunt.clues.skip(1),
        ],
      ),
    );
    File('${media.path}/$huntId/${uuid(1)}.v0.aac')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1]);
    final voiced = await open(restart: true);
    await voiced.listen();
    expect(audio.played.single, endsWith('${uuid(1)}.v0.aac'));
  });

  test('a hunt that is not ready cannot be played', () async {
    await hunts.put(readyHunt(status: 'needs_review'));
    final c = await open();
    expect(c.state.missing, isTrue);
  });

  test('help and 3D are only view switches', () async {
    final c = await open();
    c.toggleHelp();
    c.setTilted(true);
    expect((c.state.help, c.state.tilted), (true, true));
    await find(c);
    expect(c.state.help, isFalse);
    expect(c.state.tilted, isTrue);
  });
}
