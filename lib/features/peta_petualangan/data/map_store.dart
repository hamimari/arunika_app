import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/map_doc.dart';
import 'pp_db.dart';

class LocalMap {
  final String id;
  final MapDoc doc;

  /// The last document the server acknowledged; null before the first sync.
  final MapDoc? base;
  final int baseRev;
  final bool dirty;
  final DateTime updatedAt;

  const LocalMap({
    required this.id,
    required this.doc,
    this.base,
    this.baseRev = 0,
    this.dirty = false,
    required this.updatedAt,
  });

  /// Who drew how much, for the hub avatars.
  Map<String, int> get drawnBy {
    final out = {'child': 0, 'parent': 0};
    for (final layer in doc.layers) {
      for (final by in [
        ...layer.items.map((e) => e.by),
        ...layer.paths.map((e) => e.by),
        ...layer.labels.map((e) => e.by),
      ]) {
        out[by] = (out[by] ?? 0) + 1;
      }
    }
    return out;
  }
}

/// Drawings on this phone. Every edit lands here first (R2.8).
class MapStore {
  final PpDb db;
  final DateTime Function() clock;

  /// Removes files of the previous account when [claim] wipes the database.
  final Future<void> Function()? onOwnerChange;

  /// Removes a hunt with its recordings when its map is removed.
  final Future<void> Function(String huntId)? onRemoveHunt;

  Future<void> _claims = Future.value();

  MapStore(
    this.db, {
    this.clock = DateTime.now,
    this.onOwnerChange,
    this.onRemoveHunt,
  });

  LocalMap _read(Map<String, Object?> row) => LocalMap(
    id: row['id'] as String,
    doc: MapDoc.decode(row['doc'] as String),
    base: row['base_doc'] == null
        ? null
        : MapDoc.decode(row['base_doc'] as String),
    baseRev: row['base_rev'] as int,
    dirty: row['dirty'] == 1,
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  Future<List<LocalMap>> all() async {
    final rows = await (await db.database).query(
      'maps',
      where: 'deleted = 0',
      orderBy: 'updated_at DESC',
    );
    final out = <LocalMap>[];
    for (final row in rows) {
      try {
        out.add(_read(row));
      } on FormatException {
        // A document this build cannot read is left alone, not shown.
      }
    }
    return out;
  }

  Future<LocalMap?> get(String id) async {
    final rows = await (await db.database).query(
      'maps',
      where: 'id = ? AND deleted = 0',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _read(rows.first);
  }

  Future<void> _write(
    String id, {
    required MapDoc doc,
    MapDoc? base,
    required int baseRev,
    required bool dirty,
  }) async => (await db.database).insert('maps', {
    'id': id,
    'doc': doc.encode(),
    'base_doc': base?.encode(),
    'base_rev': baseRev,
    'dirty': dirty ? 1 : 0,
    'deleted': 0,
    'updated_at': clock().toUtc().toIso8601String(),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// A map made on this phone, not on the server yet.
  Future<void> create(MapDoc doc, {String? childId}) async {
    await _write(doc.mapId, doc: doc, baseRev: 0, dirty: true);
    await db.setKv('map_child:${doc.mapId}', childId);
  }

  Future<String?> childOf(String id) => db.kv('map_child:$id');

  /// A local edit.
  Future<void> saveLocal(MapDoc doc) async {
    final current = await get(doc.mapId);
    await _write(
      doc.mapId,
      doc: doc,
      base: current?.base,
      baseRev: current?.baseRev ?? 0,
      dirty: true,
    );
  }

  /// The server holds [base] at [rev]; [doc] is what the phone shows.
  Future<void> saveSynced(
    String id, {
    required MapDoc doc,
    required MapDoc base,
    required int rev,
    required bool dirty,
  }) => _write(id, doc: doc, base: base, baseRev: rev, dirty: dirty);

  /// Removes the drawing and everything made on it.
  Future<void> remove(String id) async {
    final database = await db.database;
    final hunts = await database.query(
      'hunts',
      columns: ['id'],
      where: 'map_id = ?',
      whereArgs: [id],
    );
    for (final hunt in hunts) {
      await onRemoveHunt?.call(hunt['id'] as String);
    }
    await database.delete('maps', where: 'id = ?', whereArgs: [id]);
    await database.delete('hunts', where: 'map_id = ?', whereArgs: [id]);
    await db.setKv('map_child:$id', null);
  }

  // Which account this phone's drawings belong to.
  static const _ownerKey = 'owner';

  /// Wipes the database when another account signs in, so one family's maps
  /// are never uploaded to another. Returns true when it wiped.
  Future<bool> claim(String accountId) {
    // One at a time, so a second caller cannot wipe what came after the first.
    final done = _claims.then((_) => _claim(accountId));
    _claims = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<bool> _claim(String accountId) async {
    final owner = await db.kv(_ownerKey);
    if (owner == accountId) return false;
    final wiped = owner != null;
    if (wiped) {
      await db.clear();
      await onOwnerChange?.call();
    }
    await db.setKv(_ownerKey, accountId);
    return wiped;
  }

  Future<List<Map<String, dynamic>>> jsonList(String key) async {
    final raw = await db.kv(key);
    if (raw == null) return [];
    return [
      for (final e in jsonDecode(raw) as List)
        (e as Map).cast<String, dynamic>(),
    ];
  }
}
