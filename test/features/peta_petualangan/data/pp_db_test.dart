import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fakes.dart';

void main() {
  late PpDb db;

  setUp(() => db = memoryDb());
  tearDown(() => db.close());

  test('creates the five tables of version 1', () async {
    final database = await db.database;
    final rows = await database.query(
      'sqlite_master',
      where: "type = 'table'",
    );
    expect(
      rows.map((r) => r['name']),
      containsAll(['maps', 'hunts', 'play_state', 'media', 'kv']),
    );
    expect(await database.getVersion(), 1);
  });

  test('keeps and removes small settings', () async {
    await db.setKv('a', '1');
    await db.setKv('a', '2');
    expect(await db.kv('a'), '2');
    await db.setKv('a', null);
    expect(await db.kv('a'), isNull);
  });

  test('a drawing survives the app being killed', () async {
    sqfliteFfiInit();
    final dir = tempDir();
    addTearDown(() => dir.deleteSync(recursive: true));
    PpDb open() => PpDb(
      factory: databaseFactoryFfi,
      path: () async => '${dir.path}/pp.db',
    );
    final first = open();
    await MapStore(first).create(templateDoc('halaman'), childId: 'kid');
    await first.close();

    final second = open();
    final map = (await MapStore(second).all()).single;
    expect(map.doc.layers.single.items, hasLength(4));
    expect(map.dirty, isTrue);
    expect(await MapStore(second).childOf(mapId), 'kid');
    await second.destroy();
    expect(await databaseFactoryFfi.databaseExists('${dir.path}/pp.db'), false);
  });

  test('another account signing in wipes the drawings', () async {
    var cleaned = 0;
    final store = MapStore(db, onOwnerChange: () async => cleaned++);
    expect(await store.claim('a'), isFalse);
    await store.create(templateDoc('halaman'));
    expect(await store.claim('a'), isFalse);
    expect(await store.all(), hasLength(1));
    expect(await store.claim('b'), isTrue);
    expect(await store.all(), isEmpty);
    expect(cleaned, 1);
  });

  test('an unreadable document is not listed', () async {
    final store = MapStore(db);
    await (await db.database).insert('maps', {
      'id': mapId,
      'doc': '{"photo":1}',
      'updated_at': '2026-12-08T00:00:00Z',
    });
    expect(await store.all(), isEmpty);
  });
}
