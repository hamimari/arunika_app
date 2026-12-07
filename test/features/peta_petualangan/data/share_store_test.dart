import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

final _clueId = uuid(1);
const _secret = 'Cari di bawah bantal rahasia';

Map<String, dynamic> snapshotJson({bool urls = false}) => {
  'schema': 1,
  'title': 'Harta Karun di Rumah',
  'from': 'hamiz',
  'clues': [
    {
      'id': _clueId,
      'position': 1,
      'text': _secret,
      'has_voice': true,
      if (urls) 'voice_url': '$apiBase/pp/media/v',
      if (urls) 'voice_expires_at': '2026-12-08T10:10:00Z',
      if (urls) 'riddle_audio_url': '$apiBase/pp/media/r',
    },
  ],
};

void main() {
  late PpDb db;
  late Directory root;
  late MemorySecrets secrets;
  var now = DateTime.utc(2026, 12, 8, 10);

  ShareStore store() => ShareStore(
    db: db,
    secrets: secrets,
    mediaRoot: () async => root,
    clock: () => now,
  );

  List<File> files() => root.existsSync()
      ? root.listSync(recursive: true).whereType<File>().toList()
      : [];

  final until = DateTime.utc(2026, 12, 15);

  setUp(() {
    db = memoryDb();
    root = tempDir();
    secrets = MemorySecrets();
    now = DateTime.utc(2026, 12, 8, 10);
  });

  tearDown(() async {
    await db.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('ciphertext on disk', () async {
    final shares = store();
    final voice = Uint8List.fromList(utf8.encode('VOICE-PLAINTEXT-BYTES'));
    await shares.save(shareId, until, snapshotJson(), {
      ShareStore.voiceName(_clueId): voice,
    });
    expect(files(), hasLength(2));
    for (final file in files()) {
      final raw = latin1.decode(file.readAsBytesSync());
      expect(raw, isNot(contains('Harta Karun')));
      expect(raw, isNot(contains('bantal')));
      expect(raw, isNot(contains('VOICE-PLAINTEXT')));
    }
    expect(base64Decode(secrets.values[ShareStore.keyName]!), hasLength(32));

    final loaded = (await shares.load(shareId))!;
    expect(loaded.snapshot['title'], 'Harta Karun di Rumah');
    expect(loaded.accessUntil, until);
    expect(await shares.file(shareId, ShareStore.voiceName(_clueId)), voice);
  });

  test(
    'a file moved to another name or with another key does not open',
    () async {
      final shares = store();
      await shares.save(shareId, until, snapshotJson(), {
        ShareStore.voiceName(_clueId): Uint8List.fromList([1, 2, 3]),
      });
      final voice = files().firstWhere((f) => f.path.contains('voice_'));
      final snapshot = files().firstWhere(
        (f) => f.path.endsWith('snapshot.bin'),
      );
      voice.writeAsBytesSync(snapshot.readAsBytesSync());
      expect(await shares.file(shareId, ShareStore.voiceName(_clueId)), isNull);
      secrets.values.clear();
      expect(await store().load(shareId), isNull);
    },
  );

  test('offline expiry purge', () async {
    final shares = store();
    await shares.save(shareId, until, snapshotJson());
    await (await db.database).insert('play_state', {
      'hunt_key': ShareStore.playKey(shareId),
      'json': '{}',
    });
    await shares.purgeExpired();
    expect(files(), isNotEmpty);

    now = until;
    await shares.purgeExpired();
    expect(files(), isEmpty);
    expect(await shares.ids(), isEmpty);
    expect(await (await db.database).query('play_state'), isEmpty);
  });

  test('an expired hunt cannot be loaded even before a purge ran', () async {
    final shares = store();
    await shares.save(shareId, until, snapshotJson());
    now = until.add(const Duration(seconds: 1));
    expect(await shares.load(shareId), isNull);
    expect(files(), isEmpty);
    expect(await shares.all(), isEmpty);
  });

  test('downloads the snapshot and keeps no signed URL', () async {
    final server = FakeServer(
      (call) => switch (call.path) {
        '/pp/shares/$shareId/snapshot' => Reply.data({
          'share_id': shareId,
          'access_until': until.toIso8601String(),
          'snapshot': snapshotJson(urls: true),
        }),
        '/pp/media/v' => const Reply(200, <int>[1, 2]),
        _ => const Reply(200, <int>[3, 4]),
      },
    );
    final shares = store();
    expect(await shares.download(server.api(), shareId), isTrue);
    final loaded = (await shares.all()).single;
    expect(jsonEncode(loaded.snapshot), isNot(contains('url')));
    expect(await shares.file(shareId, ShareStore.voiceName(_clueId)), [1, 2]);
    expect(await shares.file(shareId, ShareStore.riddleName(_clueId)), [3, 4]);
    // The account token never goes with a signed media link.
    for (final call in server.calls.skip(1)) {
      expect(call.headers.keys, isNot(contains('Authorization')));
    }
  });

  for (final status in [410, 404]) {
    test('purge on $status ($status purge)', () async {
      final shares = store();
      await shares.save(shareId, until, snapshotJson());
      final server = FakeServer((_) => Reply.error(status, 'SHARE_ENDED'));
      expect(await shares.download(server.api(), shareId), isFalse);
      expect(files(), isEmpty);
      expect(await shares.load(shareId), isNull);
    });
  }

  test('offline, a server error or missing audio keeps the copy', () async {
    final shares = store();
    await shares.save(shareId, until, snapshotJson());
    final server = FakeServer()..offline = true;
    expect(await shares.download(server.api(), shareId), isFalse);
    server
      ..offline = false
      ..handle = (call) => call.path.endsWith('snapshot')
          ? Reply.data({
              'access_until': until.toIso8601String(),
              'snapshot': snapshotJson(urls: true),
            })
          : Reply.error(404, 'MEDIA_NOT_FOUND');
    expect(await shares.download(server.api(), shareId), isFalse);
    expect(await shares.load(shareId), isNotNull);
  });

  test('drops copies the server no longer lists as approved', () async {
    final shares = store();
    await shares.save(shareId, until, snapshotJson());
    const preview = PpPreview(title: 'x');
    await shares.reconcile([
      const PpShareGuest(
        shareId: shareId,
        memberId: 'm',
        status: 'approved',
        preview: preview,
      ),
    ]);
    expect(await shares.ids(), [shareId]);
    await shares.reconcile(const []);
    expect(await shares.ids(), isEmpty);
  });

  test('wipe removes files and the key', () async {
    final shares = store();
    await shares.save(shareId, until, snapshotJson());
    await shares.wipe();
    expect(files(), isEmpty);
    expect(secrets.values, isEmpty);
  });

  test('a share id that is not a UUID never becomes a path', () async {
    await expectLater(
      store().save('../../x', until, snapshotJson()),
      throwsFormatException,
    );
  });
}
