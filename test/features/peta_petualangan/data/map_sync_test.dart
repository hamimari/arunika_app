import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

/// The map routes of the backend, with revisions.
class FakeMaps {
  final docs = <String, Map<String, dynamic>>{};
  final revs = <String, int>{};
  final deleted = <String>[];

  /// Changes the server copy as another phone would.
  void edit(String id, MapDoc doc) {
    docs[id] = doc.toJson();
    revs[id] = revs[id]! + 1;
  }

  Map<String, dynamic> map(String id) => {
    'id': id,
    'name': docs[id]!['name'],
    'rev': revs[id],
    'doc': docs[id],
  };

  Reply handle(Call call) {
    final id = call.path.split('/').last;
    if (call.line == 'GET /pp/maps') {
      return Reply(200, {
        'data': [for (final id in docs.keys) map(id)],
        'deleted': deleted,
      });
    }
    if (call.line == 'POST /pp/maps') {
      final body = call.json;
      final newId = body['id'] as String;
      if (!docs.containsKey(newId)) {
        docs[newId] = (body['doc'] as Map).cast<String, dynamic>();
        revs[newId] = 1;
      }
      return Reply.data(map(newId), 201);
    }
    if (!docs.containsKey(id)) return Reply.error(404, 'MAP_NOT_FOUND');
    if (call.method == 'GET') return Reply.data(map(id));
    if (call.headers['If-Match'] != '${revs[id]}') {
      return Reply.error(409, 'REV_CONFLICT', {
        'server': {'rev': revs[id], 'doc': docs[id]},
      });
    }
    docs[id] = (call.json['doc'] as Map).cast<String, dynamic>();
    revs[id] = revs[id]! + 1;
    return Reply.data({'rev': revs[id]});
  }
}

MapDoc _add(MapDoc doc, String id, String c, int x, int y) {
  final layer = doc.layers.first;
  return doc.withLayer(
    layer.copyWith(
      items: [
        ...layer.items,
        MapItem(id: id, c: c, x: x, y: y),
      ],
    ),
  );
}

List<String> _items(Map<String, dynamic> doc) => [
  for (final i in MapDoc.fromJson(doc).layers.first.items) i.id,
];

void main() {
  late FakeMaps backend;
  late FakeServer server;
  final dbs = <PpDb>[];

  (MapStore, MapSync) phone() {
    final db = memoryDb();
    dbs.add(db);
    final store = MapStore(db);
    final sync = MapSync(store: store, api: server.api(), enabled: () => true);
    addTearDown(sync.dispose);
    return (store, sync);
  }

  setUp(() {
    backend = FakeMaps();
    server = FakeServer(backend.handle);
  });

  tearDown(() async {
    for (final db in dbs) {
      await db.close();
    }
    dbs.clear();
  });

  test('offline create posts doc', () async {
    final (store, sync) = phone();
    server.offline = true;
    final doc = templateDoc('halaman', name: 'Taman');
    await store.create(doc);
    expect(await sync.syncAll(), SyncOutcome.offline);
    expect((await store.get(mapId))!.dirty, isTrue);

    server.offline = false;
    expect(await sync.syncAll(), SyncOutcome.synced);
    final post = server.calls.lastWhere((c) => c.line == 'POST /pp/maps');
    expect(post.json['id'], mapId);
    expect(post.json['template_id'], 'halaman');
    expect((post.json['doc'] as Map)['layers'], isNotEmpty);
    final local = (await store.get(mapId))!;
    expect((local.dirty, local.baseRev), (false, 1));
  });

  test('autosave debounce', () async {
    final (store, sync) = phone();
    final doc = templateDoc('halaman');
    await store.create(doc);
    await sync.syncMap(mapId);
    server.calls.clear();

    sync.edited(_add(doc, 'a', 'bunga', 1, 1));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    sync.edited(_add(doc, 'b', 'bunga', 2, 2));
    expect(
      _items((await store.get(mapId))!.doc.toJson()),
      isNot(contains('b')),
    );

    // On the phone within a second, not yet sent.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(_items((await store.get(mapId))!.doc.toJson()), contains('b'));
    expect(server.calls, isEmpty);

    // Sent once, two seconds after the last edit.
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    expect(server.lines, ['PUT /pp/maps/$mapId']);
    expect(_items(backend.docs[mapId]!), contains('b'));
  });

  test('409 merge retry once', () async {
    final (store, sync) = phone();
    final doc = templateDoc('halaman');
    await store.create(doc);
    await sync.syncMap(mapId);

    backend.edit(mapId, _add(doc, 'other', 'bunga', 1, 1));
    await store.saveLocal(_add(doc, 'mine', 'bunga', 2, 2));
    server.calls.clear();
    expect(await sync.syncMap(mapId), SyncOutcome.synced);
    expect(server.lines, ['PUT /pp/maps/$mapId', 'PUT /pp/maps/$mapId']);
    expect(server.calls.last.headers['If-Match'], '2');
    expect(_items(backend.docs[mapId]!), containsAll(['other', 'mine']));
    expect((await store.get(mapId))!.dirty, isFalse);
  });

  test('second 409 stays dirty', () async {
    final (store, sync) = phone();
    final doc = templateDoc('halaman');
    await store.create(doc);
    await sync.syncMap(mapId);
    var puts = 0;
    server.handle = (call) {
      // Another phone saves just before each of our attempts.
      if (call.method == 'PUT') {
        puts++;
        backend.edit(
          mapId,
          _add(
            MapDoc.fromJson(backend.docs[mapId]!),
            'o$puts',
            'bunga',
            puts,
            1,
          ),
        );
      }
      return backend.handle(call);
    };
    await store.saveLocal(_add(doc, 'mine', 'bunga', 2, 5));
    expect(await sync.syncMap(mapId), SyncOutcome.pending);
    expect(puts, 2);
    final local = (await store.get(mapId))!;
    expect(local.dirty, isTrue);
    expect(_items(local.doc.toJson()), containsAll(['mine', 'o1', 'o2']));
  });

  test('two phones keep each other\'s drawing', () async {
    final (storeA, syncA) = phone();
    final (storeB, syncB) = phone();
    final doc = templateDoc('halaman');
    await storeA.create(doc);
    await syncA.syncAll();
    await syncB.syncAll();
    expect((await storeB.get(mapId))!.doc.layers.first.items, hasLength(4));

    await storeA.saveLocal(_add(doc, 'fromA', 'bunga', 1, 1));
    await storeB.saveLocal(_add(doc, 'fromB', 'bunga', 2, 2));
    await syncA.syncAll();
    await syncB.syncAll();
    await syncA.syncAll();
    for (final store in [storeA, storeB]) {
      final map = (await store.get(mapId))!;
      expect(_items(map.doc.toJson()), containsAll(['fromA', 'fromB']));
      expect(map.dirty, isFalse);
    }
  });

  test('a map deleted elsewhere leaves this phone', () async {
    final (store, sync) = phone();
    await store.create(templateDoc('halaman'));
    await sync.syncAll();
    backend.docs.clear();
    backend.deleted.add(mapId);
    await sync.syncAll();
    expect(await store.get(mapId), isNull);
  });

  test('a save of a deleted map removes it', () async {
    final (store, sync) = phone();
    final doc = templateDoc('halaman');
    await store.create(doc);
    await sync.syncMap(mapId);
    backend.docs.clear();
    await store.saveLocal(_add(doc, 'a', 'bunga', 1, 1));
    expect(await sync.syncMap(mapId), SyncOutcome.removed);
    expect(await store.get(mapId), isNull);
  });

  test('the free limit is reported, and the drawing stays', () async {
    final (store, sync) = phone();
    server.handle = (_) =>
        Reply.error(403, 'PREMIUM_REQUIRED', {'limit': 'maps'});
    await store.create(templateDoc('halaman'));
    expect(await sync.syncMap(mapId), SyncOutcome.premiumRequired);
    expect(await store.get(mapId), isNotNull);
  });

  test('nothing is sent while the flag is off or signed out', () async {
    final db = memoryDb();
    dbs.add(db);
    final store = MapStore(db);
    await store.create(templateDoc('halaman'));
    for (final sync in [
      MapSync(store: store, api: server.api(), enabled: () => false),
      MapSync(
        store: store,
        api: server.api(),
        enabled: () => true,
        account: () async => null,
      ),
    ]) {
      expect(await sync.syncAll(), SyncOutcome.pending);
      expect(await sync.syncMap(mapId), SyncOutcome.pending);
      sync.dispose();
    }
    expect(server.calls, isEmpty);
  });
}
