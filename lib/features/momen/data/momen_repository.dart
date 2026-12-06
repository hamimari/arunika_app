import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/features/momen/data/momen_db.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:sqflite/sqflite.dart';

/// Local moments. The only writer of [MomenDb]; screens listen to [changes].
class MomenRepository {
  final MomenDb _db;
  final DateTime Function() _now;

  /// Removes a moment's media folder (`MomenMediaStore.deleteMoment`).
  final Future<void> Function(String childId, String momentId)? _deleteFiles;

  final _changes = StreamController<void>.broadcast();

  MomenRepository(
    this._db, {
    DateTime Function()? now,
    Future<void> Function(String childId, String momentId)? deleteFiles,
  }) : _now = now ?? DateTime.now,
       _deleteFiles = deleteFiles;

  Stream<void> get changes => _changes.stream;

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<Database> get _d => _db.database;

  // Reads --------------------------------------------------------------------

  Future<List<Moment>> moments(String childId) async {
    final rows = await (await _d).query(
      'moments',
      where: "child_id=? AND kind='moment' AND deleted=0",
      whereArgs: [childId],
      orderBy: 'moment_date DESC, updated_at DESC',
    );
    return [for (final r in rows) Moment.fromRow(r)];
  }

  Future<List<Moment>> letters(String childId) async {
    final rows = await (await _d).query(
      'moments',
      where: "child_id=? AND kind='letter' AND deleted=0",
      whereArgs: [childId],
      orderBy: 'moment_date ASC',
    );
    return [for (final r in rows) Moment.fromRow(r)];
  }

  Future<Moment?> moment(String id) async {
    final rows = await (await _d).query('moments', where: 'id=?', whereArgs: [id]);
    return rows.isEmpty ? null : Moment.fromRow(rows.first);
  }

  /// The moment attached to a growth measurement, if any.
  Future<Moment?> momentForMeasurement(String measurementId) async {
    final rows = await (await _d).query(
      'moments',
      where: "kind='moment' AND deleted=0 AND body LIKE ?",
      whereArgs: ['%"measurement_id":${jsonEncode(measurementId)}%'],
      limit: 1,
    );
    return rows.isEmpty ? null : Moment.fromRow(rows.first);
  }

  Future<Set<String>> measurementIdsWithMoments(String childId) async {
    final out = <String>{};
    for (final m in await moments(childId)) {
      final id = m.body?.measurementId;
      if (id != null) out.add(id);
    }
    return out;
  }

  Future<List<MomentMedia>> media(String momentId) async {
    final rows = await (await _d).query(
      'moment_media',
      where: 'moment_id=?',
      whereArgs: [momentId],
      orderBy: 'n',
    );
    return [for (final r in rows) MomentMedia.fromRow(r)];
  }

  Future<Map<String, List<MomentMedia>>> mediaFor(Iterable<String> ids) async {
    final out = <String, List<MomentMedia>>{};
    for (final id in ids) {
      out[id] = await media(id);
    }
    return out;
  }

  Future<Map<String, int>> countByChild() async {
    final rows = await (await _d).rawQuery(
      "SELECT child_id, COUNT(*) c FROM moments WHERE deleted=0 AND kind='moment' GROUP BY child_id",
    );
    return {for (final r in rows) r['child_id'] as String: r['c'] as int};
  }

  Future<int> totalCount(String childId) async =>
      (await countByChild())[childId] ?? 0;

  Future<int> mediaBytes() async {
    final r = await (await _d).rawQuery(
      'SELECT COALESCE(SUM(bytes),0) b FROM moment_media WHERE local_path IS NOT NULL',
    );
    return (r.first['b'] as num).toInt();
  }

  Future<bool> hasMonthlyPhoto(String childId, int monthN) async {
    for (final m in await moments(childId)) {
      if (m.tag == MomentTag.bulanan && m.body?.monthN == monthN) return true;
    }
    return false;
  }

  /// Month number → cover media of its monthly photo.
  Future<Map<int, MomentMedia>> monthlyCovers(String childId) async {
    final out = <int, MomentMedia>{};
    for (final m in await moments(childId)) {
      final n = m.body?.monthN;
      if (m.tag != MomentTag.bulanan || n == null || out.containsKey(n)) continue;
      final media = await this.media(m.id);
      final cover = media.where((x) => x.kind == 'photo').toList();
      if (cover.isNotEmpty) out[n] = cover.first;
    }
    return out;
  }

  // Writes -------------------------------------------------------------------

  /// Saves a moment or letter as dirty and queues its upload.
  Future<void> save(Moment moment, [List<MomentMedia> media = const []]) async {
    final d = await _d;
    final saved = moment.copyWith(dirty: true, updatedAt: _now());
    await d.transaction((tx) async {
      await _upsertMoment(tx, saved.toRow());
      final keep = media.map((m) => m.n).toSet();
      final existing = await tx.query('moment_media', where: 'moment_id=?', whereArgs: [moment.id]);
      for (final row in existing) {
        final n = row['n'] as int;
        if (!keep.contains(n)) {
          await tx.delete('moment_media', where: 'moment_id=? AND n=?', whereArgs: [moment.id, n]);
          final fid = row['drive_file_id'] as String?;
          if (fid != null) await _enqueue(tx, 'drive_delete', fid);
        }
      }
      for (final m in media) {
        await tx.insert('moment_media', m.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
        if (m.uploadState == 'pending' && m.localPath != null) {
          await _enqueue(tx, 'drive_upload', '${moment.id}:${m.n}');
        }
      }
      await _enqueue(tx, 'put', moment.id);
    });
    _notify();
  }

  /// Tombstones locally, queues the server and Drive deletes, drops the files.
  Future<void> delete(String id) async {
    final d = await _d;
    final m = await moment(id);
    if (m == null) return;
    await d.transaction((tx) async {
      await tx.update(
        'moments',
        m.copyWith(deleted: true, dirty: true, updatedAt: _now()).toRow(),
        where: 'id=?',
        whereArgs: [id],
      );
      final media = await tx.query('moment_media', where: 'moment_id=?', whereArgs: [id]);
      for (final row in media) {
        final fid = row['drive_file_id'] as String?;
        if (fid != null) await _enqueue(tx, 'drive_delete', fid);
      }
      await tx.delete('moment_media', where: 'moment_id=?', whereArgs: [id]);
      await tx.delete('sync_queue', where: "op IN ('put','drive_upload') AND ref LIKE ?", whereArgs: ['$id%']);
      await _enqueue(tx, 'delete', id);
    });
    await _deleteFiles?.call(m.childId, id);
    _notify();
  }

  /// Update-or-insert: `REPLACE` would cascade-delete the media rows.
  Future<void> _upsertMoment(DatabaseExecutor tx, Map<String, Object?> row) async {
    final n = await tx.update('moments', row, where: 'id=?', whereArgs: [row['id']]);
    if (n == 0) await tx.insert('moments', row);
  }

  Future<void> _enqueue(DatabaseExecutor tx, String op, String ref) =>
      tx.insert(
        'sync_queue',
        {'op': op, 'ref': ref, 'attempts': 0, 'next_at': _now().toUtc().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> enqueue(String op, String ref) async => _enqueue(await _d, op, ref);

  // Sync ---------------------------------------------------------------------

  Future<List<SyncOp>> dueOps({DateTime? now}) async {
    final at = (now ?? _now()).toUtc().toIso8601String();
    final rows = await (await _d).query(
      'sync_queue',
      where: 'next_at<=?',
      whereArgs: [at],
      orderBy: 'id',
    );
    return [for (final r in rows) _op(r)];
  }

  SyncOp _op(Map<String, Object?> r) => SyncOp(
    r['id'] as int,
    r['op'] as String,
    r['ref'] as String,
    r['attempts'] as int,
    DateTime.parse(r['next_at'] as String),
  );

  Future<int> pendingCount(String op) async => Sqflite.firstIntValue(
    await (await _d).rawQuery('SELECT COUNT(*) FROM sync_queue WHERE op=?', [op]),
  ) ?? 0;

  Future<int> queueLength() async => Sqflite.firstIntValue(
    await (await _d).rawQuery('SELECT COUNT(*) FROM sync_queue'),
  ) ?? 0;

  Future<void> removeOp(int id) async =>
      (await _d).delete('sync_queue', where: 'id=?', whereArgs: [id]);

  /// Backoff 1 / 5 / 30 minutes.
  Future<void> failOp(SyncOp op) async {
    const minutes = [1, 5, 30];
    final wait = minutes[op.attempts.clamp(0, 2)];
    await (await _d).update(
      'sync_queue',
      {
        'attempts': op.attempts + 1,
        'next_at': _now().add(Duration(minutes: wait)).toUtc().toIso8601String(),
      },
      where: 'id=?',
      whereArgs: [op.id],
    );
  }

  /// After a successful push: new server version, clean again.
  Future<void> markPushed(String id, int version) async {
    await (await _d).update(
      'moments',
      {'version': version, 'dirty': 0},
      where: 'id=?',
      whereArgs: [id],
    );
    _notify();
  }

  Future<void> setVersion(String id, int version, {bool? dirty}) async {
    await (await _d).update(
      'moments',
      {'version': version, if (dirty != null) 'dirty': dirty ? 1 : 0},
      where: 'id=?',
      whereArgs: [id],
    );
  }

  /// Stores a record pulled from the server (not dirty), keeping local media
  /// state and adding rows for media that only the body describes.
  Future<void> applyRemote(Moment remote) async {
    final d = await _d;
    await d.transaction((tx) async {
      await _upsertMoment(tx, remote.copyWith(dirty: false).toRow());
      final infos = remote.body?.media ?? const <MediaInfo>[];
      final have = {
        for (final r in await tx.query('moment_media', where: 'moment_id=?', whereArgs: [remote.id]))
          r['n'] as int: MomentMedia.fromRow(r),
      };
      for (final i in infos) {
        final mine = have[i.n];
        final row = MomentMedia(
          momentId: remote.id,
          n: i.n,
          kind: i.kind,
          localPath: mine?.localPath,
          thumbPath: mine?.thumbPath,
          driveFileId: i.driveFileId ?? mine?.driveFileId,
          uploadState: mine?.uploadState ?? (i.driveFileId != null ? 'done' : 'none'),
          bytes: i.bytes,
          sha256: i.sha256,
          w: i.w,
          h: i.h,
          durationMs: i.durationMs,
        );
        await tx.insert('moment_media', row.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final keep = infos.map((i) => i.n).toSet();
      for (final n in have.keys) {
        if (!keep.contains(n)) {
          await tx.delete('moment_media', where: 'moment_id=? AND n=?', whereArgs: [remote.id, n]);
        }
      }
    });
    _notify();
  }

  /// A deleted record on the server (or reconciled away): removes it and its files.
  Future<void> deleteLocal(String id) async {
    final m = await moment(id);
    final d = await _d;
    await d.delete('moments', where: 'id=?', whereArgs: [id]);
    await d.delete('sync_queue', where: 'ref LIKE ?', whereArgs: ['$id%']);
    if (m != null) await _deleteFiles?.call(m.childId, id);
    _notify();
  }

  Future<List<String>> allIds() async => [
    for (final r in await (await _d).query('moments', columns: ['id'], where: 'dirty=0'))
      r['id'] as String,
  ];

  Future<void> updateMedia(MomentMedia m) async {
    await (await _d).insert('moment_media', m.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
    _notify();
  }

  /// Sets the Drive id of a media row and in the moment body, marking it dirty.
  Future<void> setDriveFileId(String momentId, int n, String fileId) async {
    final m = await moment(momentId);
    if (m == null || m.body == null) return;
    final media = await this.media(momentId);
    final row = media.where((x) => x.n == n).toList();
    if (row.isNotEmpty) {
      await updateMedia(row.first.copyWith(driveFileId: fileId, uploadState: 'done'));
    }
    final body = m.body!.copy();
    body.media = [
      for (final i in body.media) i.n == n ? i.copyWith(driveFileId: fileId) : i,
    ];
    await (await _d).update(
      'moments',
      m.copyWith(body: body, dirty: true).toRow(),
      where: 'id=?',
      whereArgs: [momentId],
    );
    await enqueue('put', momentId);
    _notify();
  }

  // KV and pending records ------------------------------------------------------

  Future<String?> kv(String key) async {
    final r = await (await _d).query('momen_kv', where: 'k=?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  Future<void> setKv(String key, String? value) async {
    final d = await _d;
    if (value == null) {
      await d.delete('momen_kv', where: 'k=?', whereArgs: [key]);
    } else {
      await d.insert('momen_kv', {'k': key, 'v': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> putPending(String id, String json) async => (await _d).insert(
    'pending_records',
    {'id': id, 'json': json},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<Map<String, String>> pending() async => {
    for (final r in await (await _d).query('pending_records'))
      r['id'] as String: r['json'] as String,
  };

  Future<void> dropPending(String id) async =>
      (await _d).delete('pending_records', where: 'id=?', whereArgs: [id]);

  /// Account deletion: wipes the database and media folder.
  Future<void> destroy({Directory? mediaRoot}) async {
    await _db.destroy();
    if (mediaRoot != null && mediaRoot.existsSync()) {
      await mediaRoot.delete(recursive: true);
    }
  }
}
