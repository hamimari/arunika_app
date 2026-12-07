import 'dart:io';

import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_api.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

final _c1 = uuid(1), _c2 = uuid(2);

Hunt hunt({String status = 'ready', int rev = 2, int voiceVersion = 1}) => Hunt(
  id: huntId,
  mapId: mapId,
  title: 'Harta',
  status: status,
  rev: rev,
  clues: [
    Clue(
      id: _c1,
      position: 1,
      layer: 'luar',
      x: 1,
      y: 1,
      hasVoice: true,
      voiceVersion: voiceVersion,
    ),
    Clue(
      id: _c2,
      position: 2,
      layer: 'luar',
      x: 3,
      y: 3,
      isTreasure: true,
      riddleId: 'r1',
      riddleAudioUrl: '$apiBase/audio/r1.aac',
    ),
  ],
);

void main() {
  late PpDb db;
  late Directory root;
  late FakeServer server;
  late HuntRepository hunts;

  List<String> files() => root.existsSync()
      ? (root
            .listSync(recursive: true)
            .whereType<File>()
            .map((f) => f.uri.pathSegments.last)
            .toList()
          ..sort())
      : [];

  Reply media(Call call) {
    if (call.path == '/pp/clues/$_c1/voice') {
      return Reply.data({'url': '$apiBase/pp/media/t'});
    }
    return const Reply(200, <int>[255, 241]);
  }

  Future<String?> ask() async => 'gate';

  setUp(() {
    db = memoryDb();
    root = tempDir();
    server = FakeServer(media);
    hunts = HuntRepository(
      api: server.api(),
      db: db,
      gate: openGate(),
      mediaRoot: () async => root,
    );
  });

  tearDown(() async {
    await db.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('downloads voices and riddle audio', () async {
    expect(await hunts.download(hunt()), isTrue);
    expect(files(), ['$_c1.v1.aac', '$_c2.riddle']);
    final stored = (await hunts.get(huntId))!;
    expect(stored.downloaded, isTrue);
    expect(await hunts.voiceFile(huntId, stored.hunt.clues.first), isNotNull);
    expect(await hunts.riddleFile(huntId, stored.hunt.clues.last), isNotNull);

    // Offline afterwards: nothing is fetched again.
    server.calls.clear();
    server.offline = true;
    expect(await hunts.download(hunt()), isTrue);
    expect(server.calls, isEmpty);
  });

  test('a replaced recording does not stay on the phone', () async {
    await hunts.download(hunt());
    await hunts.download(hunt(voiceVersion: 2));
    expect(files(), ['$_c1.v2.aac', '$_c2.riddle']);
  });

  test('missing audio leaves the hunt not downloaded', () async {
    server.offline = true;
    expect(await hunts.download(hunt()), isFalse);
    expect((await hunts.get(huntId))!.downloaded, isFalse);
  });

  test('voices removed with hunt', () async {
    await hunts.download(hunt());
    await (await db.database).insert('play_state', {
      'hunt_key': huntId,
      'json': '{}',
    });
    server.handle = (_) => const Reply(204);
    await hunts.delete(huntId, ask);
    expect(files(), isEmpty);
    expect(await hunts.get(huntId), isNull);
    expect(await (await db.database).query('play_state'), isEmpty);
    expect(server.calls.last.line, 'DELETE /pp/hunts/$huntId');
    expect(server.calls.last.headers[parentGateHeader], 'gate');
  });

  test('a hunt gone from the server loses its voices too', () async {
    await hunts.download(hunt());
    server.handle = (_) => Reply.data(<Object>[]);
    await hunts.refresh(mapId);
    expect(files(), isEmpty);
    expect(await hunts.list(mapId: mapId), isEmpty);
  });

  test('refresh downloads ready hunts and keeps unsent drafts', () async {
    final draft = Hunt(id: uuid(9), mapId: mapId, title: 'Draf');
    await hunts.put(draft, dirty: true);
    server.handle = (call) {
      if (call.path == '/pp/maps/$mapId/hunts') {
        return Reply.data([
          {'id': huntId, 'rev': 2, 'status': 'ready'},
        ]);
      }
      if (call.path == '/pp/hunts/$huntId') return Reply.data(hunt().toJson());
      return media(call);
    };
    await hunts.refresh(mapId);
    expect((await hunts.list(mapId: mapId)).map((h) => h.hunt.id).toSet(), {
      huntId,
      uuid(9),
    });
    expect(files(), hasLength(2));
    server.calls.clear();
    await hunts.refresh(mapId);
    expect(server.lines, ['GET /pp/maps/$mapId/hunts']);
  });

  test('keeps the draft when saving fails, and sends If-Match', () async {
    server.offline = true;
    await expectLater(
      hunts.save(hunt(status: 'draft'), ask),
      throwsA(isA<PpApiError>().having((e) => e.offline, 'offline', true)),
    );
    expect((await hunts.get(huntId))!.dirty, isTrue);

    server
      ..offline = false
      ..handle = (call) => Reply.data({
        'hunt': hunt(status: 'draft', rev: 3).toJson(),
        'problems': [
          {'code': 'TOO_FEW_CLUES'},
        ],
        'warnings': <Object>[],
      });
    final result = await hunts.save(hunt(status: 'draft'), ask);
    expect(result.problems.single['code'], 'TOO_FEW_CLUES');
    final call = server.calls.last;
    expect(call.headers['If-Match'], '2');
    expect(call.headers[parentGateHeader], 'gate');
    // Only client fields are sent.
    expect(
      ((call.json['clues'] as List).first as Map).keys,
      isNot(contains('has_voice')),
    );
    expect((await hunts.get(huntId))!.dirty, isFalse);
  });

  test('create, ready and voice calls are gated', () async {
    server.handle = (call) {
      if (call.line == 'POST /pp/maps/$mapId/hunts') {
        return Reply.data(hunt(status: 'draft').toJson(), 201);
      }
      if (call.line == 'POST /pp/hunts/$huntId/ready') {
        return Reply.data(hunt().toJson());
      }
      if (call.line == 'POST /pp/clues/$_c1/voice') {
        return Reply.data({'clue_id': _c1, 'voice_ms': 1200});
      }
      if (call.method == 'DELETE') return const Reply(204);
      return media(call);
    };
    await hunts.create(
      mapId: mapId,
      id: huntId,
      title: 'Harta',
      createdBy: 'parent',
      ask: ask,
    );
    await hunts.ready(hunt(), ask);
    expect(files(), hasLength(2));
    final recorded = hunt().clues.first;
    expect(recorded.hasVoice, isTrue);
    await hunts.uploadVoice(_c1, File('pubspec.yaml').readAsBytesSync(), ask);
    await hunts.deleteVoice(_c1, ask);
    for (final call in server.calls.where((c) => c.method != 'GET')) {
      expect(call.headers[parentGateHeader], 'gate', reason: call.line);
    }
  });
}
