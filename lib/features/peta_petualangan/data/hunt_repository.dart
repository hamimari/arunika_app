import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/hunt.dart';
import 'pp_api.dart';
import 'pp_db.dart';
import 'pp_files.dart';
import 'pp_models.dart';

typedef AskGate = Future<String?> Function();

class LocalHunt {
  final Hunt hunt;

  /// Edited on this phone and not saved to the server yet.
  final bool dirty;

  /// Ready for offline play.
  final bool downloaded;

  const LocalHunt(this.hunt, {this.dirty = false, this.downloaded = false});
}

class HuntSaveResult {
  final Hunt hunt;
  final List<Json> problems;
  final List<Json> warnings;

  const HuntSaveResult(this.hunt, this.problems, this.warnings);
}

/// Hunts: gated writes, local drafts, and offline copies of ready hunts.
class HuntRepository {
  final PpApi api;
  final PpDb db;
  final ServerParentGate gate;
  final Future<Directory> Function() mediaRoot;

  /// Counts up when hunts on this phone change, for the Belajar card.
  final changes = ValueNotifier<int>(0);

  HuntRepository({
    required this.api,
    required this.db,
    required this.gate,
    Future<Directory> Function()? mediaRoot,
  }) : mediaRoot = mediaRoot ?? ppMediaRoot;

  LocalHunt _read(Map<String, Object?> row) => LocalHunt(
    Hunt.fromJson(asJson(jsonDecode(row['json'] as String))),
    dirty: row['dirty'] == 1,
    downloaded: row['downloaded'] == 1,
  );

  Future<List<LocalHunt>> list({String? mapId}) async {
    final rows = await (await db.database).query(
      'hunts',
      where: mapId == null ? null : 'map_id = ?',
      whereArgs: mapId == null ? null : [mapId],
    );
    return [for (final r in rows) _read(r)];
  }

  Future<LocalHunt?> get(String id) async {
    final rows = await (await db.database).query(
      'hunts',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _read(rows.first);
  }

  Future<void> put(
    Hunt hunt, {
    bool dirty = false,
    bool downloaded = false,
  }) async {
    await (await db.database).insert('hunts', {
      'id': hunt.id,
      'map_id': hunt.mapId,
      'json': jsonEncode(hunt.toJson()),
      'rev': hunt.rev,
      'dirty': dirty ? 1 : 0,
      'downloaded': downloaded ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    changes.value++;
  }

  Future<Hunt> create({
    required String mapId,
    required String id,
    required String title,
    required String createdBy,
    required AskGate ask,
  }) async {
    final hunt = await gate.run(
      ask,
      (token) => api.createHunt(
        mapId,
        id: id,
        title: title,
        createdBy: createdBy,
        gate: token,
      ),
    );
    await put(hunt);
    return hunt;
  }

  /// Saves the draft locally first, so nothing typed is lost, then sends it.
  Future<HuntSaveResult> save(Hunt hunt, AskGate ask) async {
    await put(hunt, dirty: true);
    final (saved, problems, warnings) = await gate.run(
      ask,
      (token) => api.saveHunt(hunt, token),
    );
    await put(saved);
    return HuntSaveResult(saved, problems, warnings);
  }

  Future<Hunt> ready(Hunt hunt, AskGate ask) async {
    final ready = await gate.run(ask, (token) => api.readyHunt(hunt, token));
    await put(ready);
    await download(ready);
    return ready;
  }

  Future<Hunt> fetch(String id) async {
    final hunt = await api.getHunt(id);
    await put(hunt);
    return hunt;
  }

  Future<void> delete(String id, AskGate ask) async {
    await gate.run(ask, (token) => api.deleteHunt(id, token));
    await remove(id);
  }

  /// Removes the local copy with its voice and riddle files.
  Future<void> remove(String id) async {
    final database = await db.database;
    await database.delete('hunts', where: 'id = ?', whereArgs: [id]);
    await database.delete('play_state', where: 'hunt_key = ?', whereArgs: [id]);
    changes.value++;
    if (isUuid(id)) {
      final dir = Directory(p.join((await mediaRoot()).path, id));
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  /// Brings the map's hunts up to date and downloads the ready ones. Drafts
  /// with unsent edits are kept as they are.
  Future<void> refresh(String mapId) async {
    final remote = await api.mapHunts(mapId);
    final ids = <String>{};
    for (final summary in remote) {
      final id = summary['id'] as String;
      ids.add(id);
      final local = await get(id);
      if (local?.dirty == true) continue;
      if (local != null &&
          local.hunt.rev == (summary['rev'] as num).toInt() &&
          local.hunt.status == summary['status'] &&
          (!local.hunt.isReady || local.downloaded)) {
        continue;
      }
      final hunt = await api.getHunt(id);
      await put(hunt);
      if (hunt.isReady) await download(hunt);
    }
    for (final local in await list(mapId: mapId)) {
      if (!ids.contains(local.hunt.id) && !local.dirty) {
        await remove(local.hunt.id);
      }
    }
  }

  Future<File> _file(String huntId, String name) async =>
      File(p.join((await mediaRoot()).path, checkId(huntId), name));

  static String _voiceName(Clue c) =>
      '${checkId(c.id)}.v${c.voiceVersion}.aac';

  static String _riddleName(Clue c) => '${checkId(c.id)}.riddle';

  Future<File?> voiceFile(String huntId, Clue clue) async {
    if (!clue.hasVoice) return null;
    final file = await _file(huntId, _voiceName(clue));
    return await file.exists() ? file : null;
  }

  Future<File?> riddleFile(String huntId, Clue clue) async {
    if (clue.riddleId == null) return null;
    final file = await _file(huntId, _riddleName(clue));
    return await file.exists() ? file : null;
  }

  /// Voices and riddle audio of a hunt, so it plays with no network (R4.10).
  /// Returns false when something is still missing.
  Future<bool> download(Hunt hunt) async {
    var complete = true;
    final wanted = <String>{};
    for (final clue in hunt.clues) {
      try {
        if (clue.hasVoice) {
          wanted.add(_voiceName(clue));
          final file = await _file(hunt.id, _voiceName(clue));
          if (!await file.exists()) {
            await _write(
              file,
              await api.download(await api.voiceUrl(clue.id)),
            );
          }
        }
        final audio = clue.riddleAudioUrl;
        if (audio != null && audio.isNotEmpty) {
          wanted.add(_riddleName(clue));
          final file = await _file(hunt.id, _riddleName(clue));
          if (!await file.exists()) {
            await _write(file, await api.download(audio));
          }
        }
      } on PpApiError catch (e) {
        AppLogger.warning('Clue audio missing: ${e.code}', name: 'PpHunt');
        complete = false;
      } on FormatException {
        complete = false;
      }
    }
    // Replaced and removed recordings do not stay on the phone.
    final dir = Directory(p.join((await mediaRoot()).path, checkId(hunt.id)));
    if (await dir.exists()) {
      await for (final entry in dir.list()) {
        if (entry is File && !wanted.contains(p.basename(entry.path))) {
          await entry.delete();
        }
      }
    }
    await put(hunt, downloaded: complete);
    return complete;
  }

  Future<void> _write(File file, Uint8List bytes) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes);
    await temp.rename(file.path);
  }

  Future<int> uploadVoice(String clueId, Uint8List bytes, AskGate ask) =>
      gate.run(ask, (token) => api.uploadVoice(clueId, bytes, token));

  Future<void> deleteVoice(String clueId, AskGate ask) =>
      gate.run(ask, (token) => api.deleteVoice(clueId, token));
}
