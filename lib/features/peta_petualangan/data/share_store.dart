import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'pp_api.dart';
import 'pp_db.dart';
import 'pp_files.dart';
import 'pp_models.dart';

/// Where the encryption key of received hunts lives.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureSecretStore implements SecretStore {
  final FlutterSecureStorage storage;

  const SecureSecretStore([this.storage = const FlutterSecureStorage()]);

  @override
  Future<String?> read(String key) => storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => storage.delete(key: key);
}

class ReceivedHunt {
  final String shareId;
  final DateTime accessUntil;
  final Json snapshot;

  const ReceivedHunt(this.shareId, this.accessUntil, this.snapshot);
}

/// Hunts received from another family: AES-GCM on disk, deleted when access
/// ends, even offline (design S5, R5.6, R5.8). Plaintext is never written.
class ShareStore {
  static const keyName = 'pp_share_key_v1';
  static const _snapshotName = 'snapshot';

  final PpDb db;
  final SecretStore secrets;
  final Future<Directory> Function() mediaRoot;
  final DateTime Function() clock;
  final _cipher = AesGcm.with256bits();
  Future<SecretKey>? _keyFuture;

  /// Moves on at every [purgeAll], so a download that was already running
  /// when the family signed out keeps nothing.
  int _session = 0;

  ShareStore({
    required this.db,
    SecretStore? secrets,
    Future<Directory> Function()? mediaRoot,
    this.clock = DateTime.now,
  }) : secrets = secrets ?? const SecureSecretStore(),
       mediaRoot = mediaRoot ?? ppMediaRoot;

  static String playKey(String shareId) => 'share:$shareId';

  /// Read or made once: two first downloads must not each make a key.
  Future<SecretKey> _key() => _keyFuture ??= _loadKey().onError((e, s) {
    _keyFuture = null;
    Error.throwWithStackTrace(e!, s);
  });

  Future<SecretKey> _loadKey() async {
    final stored = await secrets.read(keyName);
    if (stored != null) return SecretKey(base64Decode(stored));
    final key = await _cipher.newSecretKey();
    await secrets.write(keyName, base64Encode(await key.extractBytes()));
    return key;
  }

  Future<Directory> _dir([String? shareId]) async => Directory(
    p.join(
      (await mediaRoot()).path,
      'received',
      shareId == null ? '' : checkId(shareId),
    ),
  );

  Future<void> _seal(String shareId, String name, List<int> bytes) async {
    final box = await _cipher.encrypt(
      bytes,
      secretKey: await _key(),
      // Binds a file to its share and name, so files cannot be swapped.
      aad: utf8.encode('$shareId/$name'),
    );
    final file = File(p.join((await _dir(shareId)).path, '$name.bin'));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(box.concatenation());
  }

  Future<Uint8List?> _open(String shareId, String name) async {
    final file = File(p.join((await _dir(shareId)).path, '$name.bin'));
    if (!await file.exists()) return null;
    try {
      final box = SecretBox.fromConcatenation(
        await file.readAsBytes(),
        nonceLength: _cipher.nonceLength,
        macLength: _cipher.macAlgorithm.macLength,
      );
      return Uint8List.fromList(
        await _cipher.decrypt(
          box,
          secretKey: await _key(),
          aad: utf8.encode('$shareId/$name'),
        ),
      );
    } catch (e) {
      AppLogger.warning('Received hunt file unreadable', name: 'PpShare');
      return null;
    }
  }

  Future<void> save(
    String shareId,
    DateTime accessUntil,
    Json snapshot, [
    Map<String, Uint8List> files = const {},
  ]) async {
    final old = await _dir(shareId);
    if (await old.exists()) await old.delete(recursive: true);
    // Listed before anything is written, so no file is ever untracked.
    await (await db.database).insert('media', {
      'key': playKey(shareId),
      'path': checkId(shareId),
      'kind': 'share',
      'expires_at': accessUntil.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    try {
      for (final entry in files.entries) {
        await _seal(shareId, entry.key, entry.value);
      }
      // Last: a copy cut short has no snapshot and is fetched again.
      await _seal(shareId, _snapshotName, utf8.encode(jsonEncode(snapshot)));
    } catch (_) {
      await purge(shareId);
      rethrow;
    }
  }

  /// Names of the files kept for a clue.
  static String voiceName(String clueId) => 'voice_${checkId(clueId)}';
  static String riddleName(String clueId) => 'riddle_${checkId(clueId)}';

  Future<Uint8List?> file(String shareId, String name) => _open(shareId, name);

  Future<List<String>> ids() async => [
    for (final row in await (await db.database).query(
      'media',
      where: 'kind = ?',
      whereArgs: ['share'],
    ))
      row['path'] as String,
  ];

  /// The stored hunt, or null (and deleted) once access has ended.
  Future<ReceivedHunt?> load(String shareId) async {
    final rows = await (await db.database).query(
      'media',
      where: 'key = ?',
      whereArgs: [playKey(shareId)],
    );
    if (rows.isEmpty) return null;
    final until = DateTime.tryParse(rows.first['expires_at'] as String? ?? '');
    if (until == null || !until.isAfter(clock())) {
      await purge(shareId);
      return null;
    }
    final bytes = await _open(shareId, _snapshotName);
    if (bytes == null) return null;
    return ReceivedHunt(shareId, until, asJson(jsonDecode(utf8.decode(bytes))));
  }

  Future<List<ReceivedHunt>> all() async {
    await purgeExpired();
    final out = <ReceivedHunt>[];
    for (final id in await ids()) {
      final hunt = await load(id);
      if (hunt != null) out.add(hunt);
    }
    return out;
  }

  Future<void> purge(String shareId) async {
    final database = await db.database;
    await database.delete(
      'media',
      where: 'key = ?',
      whereArgs: [playKey(shareId)],
    );
    await database.delete(
      'play_state',
      where: 'hunt_key = ?',
      whereArgs: [playKey(shareId)],
    );
    if (isUuid(shareId)) {
      final dir = await _dir(shareId);
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  /// Run on every hub open; needs no network.
  Future<void> purgeExpired() async {
    final rows = await (await db.database).query(
      'media',
      where: 'kind = ?',
      whereArgs: ['share'],
    );
    for (final row in rows) {
      final until = DateTime.tryParse(row['expires_at'] as String? ?? '');
      if (until == null || !until.isAfter(clock())) {
        await purge(row['path'] as String);
      }
    }
  }

  /// Logout: no received hunt stays behind.
  Future<void> purgeAll() async {
    _session++;
    for (final id in await ids()) {
      await purge(id);
    }
    final dir = await _dir();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> wipe() async {
    await purgeAll();
    await secrets.delete(keyName);
    _keyFuture = null;
  }

  /// Fetches the snapshot of an approved share with its audio. Answers false
  /// and deletes the local copy when the share is gone or paused (404/410).
  Future<bool> download(PpApi api, String shareId) async {
    final session = _session;
    final Json data;
    try {
      data = await api.snapshot(shareId);
    } on PpApiError catch (e) {
      if (e.status == 404 || e.status == 410) await purge(shareId);
      return false;
    }
    try {
      final until = DateTime.parse(data['access_until'] as String);
      final snapshot = asJson(data['snapshot']);
      final files = <String, Uint8List>{};
      final clues = <Json>[];
      for (final raw in asJsonList(snapshot['clues'])) {
        // Signed URLs expire and are not kept.
        final clue = Json.of(raw);
        final id = clue['id'] as String;
        final voice = clue.remove('voice_url') as String?;
        clue.remove('voice_expires_at');
        final riddle = clue.remove('riddle_audio_url') as String?;
        if (voice != null) files[voiceName(id)] = await api.download(voice);
        if (riddle != null) {
          files[riddleName(id)] = await api.download(riddle);
        }
        clues.add(clue);
      }
      if (session != _session) return false;
      await save(shareId, until, {...snapshot, 'clues': clues}, files);
      if (session != _session) {
        await purge(shareId);
        return false;
      }
      return true;
    } on PpApiError catch (e) {
      // A missing audio file says nothing about the share itself.
      AppLogger.warning('Received audio missing: ${e.code}', name: 'PpShare');
      return false;
    } on FormatException {
      return false;
    }
  }

  /// Drops local copies the server no longer lists as approved and playable.
  Future<void> reconcile(List<PpShareGuest> received) async {
    final approved = {
      for (final r in received)
        if (r.playable) r.shareId,
    };
    for (final id in await ids()) {
      if (!approved.contains(id)) await purge(id);
    }
  }
}
