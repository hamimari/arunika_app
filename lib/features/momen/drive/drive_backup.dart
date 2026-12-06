import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:shared_preferences/shared_preferences.dart';

class DriveException implements Exception {
  /// drive_auth | drive_quota | drive_folder_missing | drive_network
  final String code;
  const DriveException(this.code);

  @override
  String toString() => 'DriveException($code)';
}

/// Backs the moment files up to the family's Google Drive (design D5).
class DriveBackup implements DriveQueue {
  /// Result of the Drive spike (tasks 0.1): can the second parent's Google
  /// account read files the first account created, with `drive.file`?
  /// Not yet run, so the default is fallback F1: every phone backs its own
  /// photos up to its own folder and other phones show "Foto ada di HP …".
  static const crossAccountRead = false;

  static const rootFolderName = 'arunika · Momen keluarga';
  static const keyBackupName = 'momen_key_backup.json';
  static const lastBackupKey = 'drive_last_backup';
  static const _wifiKey = 'momen_wifi_only';
  static const _folderKey = 'drive_folder_id';
  static const _childFoldersKey = 'drive_child_folders';

  final DriveAuth auth;
  final MomenApi api;
  final MomenRepository repo;
  final MomenMediaStore media;
  final MomenKeyring keyring;
  final MomenCrypto crypto;
  final Future<String> Function(String childId) childName;
  final Future<List<ConnectivityResult>> Function() _connectivity;
  final DateTime Function() _now;

  final _failedDownloads = <String>{};

  DriveBackup({
    required this.auth,
    required this.api,
    required this.repo,
    required this.media,
    required this.keyring,
    required this.crypto,
    required this.childName,
    Future<List<ConnectivityResult>> Function()? connectivity,
    DateTime Function()? now,
  }) : _connectivity = connectivity ?? Connectivity().checkConnectivity,
       _now = now ?? DateTime.now;

  static Future<bool> wifiOnly() async =>
      (await SharedPreferences.getInstance()).getBool(_wifiKey) ?? true;

  static Future<void> setWifiOnly(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_wifiKey, on);

  Future<bool> _allowed() async {
    if (!await wifiOnly()) return true;
    final c = await _connectivity();
    return c.contains(ConnectivityResult.wifi) || c.contains(ConnectivityResult.ethernet);
  }

  DriveException _map(Object e) {
    if (e is DriveException) return e;
    if (e is DriveAuthException) return const DriveException('drive_auth');
    if (e is drive.DetailedApiRequestError) {
      final reason = e.errors.isEmpty ? '' : (e.errors.first.reason ?? '');
      if (e.status == 401) return const DriveException('drive_auth');
      if (e.status == 404) return const DriveException('drive_folder_missing');
      if (reason.contains('storageQuota') || reason == 'quotaExceeded') {
        return const DriveException('drive_quota');
      }
      if (e.status == 403) return const DriveException('drive_auth');
    }
    return const DriveException('drive_network');
  }

  Future<T> _api<T>(Future<T> Function(drive.DriveApi) f) async {
    try {
      final client = await auth.client();
      try {
        return await f(drive.DriveApi(client));
      } finally {
        client.close();
      }
    } catch (e) {
      throw _map(e);
    }
  }

  // Folders ------------------------------------------------------------------

  Future<String> _createFolder(drive.DriveApi d, String name, [String? parent]) async {
    final f = await d.files.create(
      drive.File(
        name: name,
        mimeType: 'application/vnd.google-apps.folder',
        parents: parent == null ? null : [parent],
      ),
      $fields: 'id',
    );
    return f.id!;
  }

  Future<bool> _usable(drive.DriveApi d, String id) async {
    try {
      final f = await d.files.get(id, $fields: 'id,trashed') as drive.File;
      return f.trashed != true;
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status == 404) return false;
      rethrow;
    }
  }

  /// The family root folder: stored id, else the account's shared link when
  /// readable, else a new folder (also saved with `PUT /momen/drive-link`
  /// when nobody has one yet).
  Future<String> ensureFolder() async {
    final stored = await repo.kv(_folderKey);
    return _api((d) async {
      if (stored != null && await _usable(d, stored)) return stored;
      final link = await api.driveLink();
      String? id;
      if (link != null && (stored == null || link.folderId != stored)) {
        try {
          if (await _usable(d, link.folderId)) id = link.folderId;
        } catch (_) {}
      }
      var created = false;
      if (id == null) {
        id = await _createFolder(d, rootFolderName);
        created = true;
        await repo.setKv(_childFoldersKey, null);
      }
      await repo.setKv(_folderKey, id);
      // The first folder (or the owner's replacement) is the family's link;
      // under fallback F1 other phones keep their own and leave the link be.
      if (created && (link == null || link.ownerDeviceId == await keyring.deviceId())) {
        await api.putDriveLink(folderId: id, lastBackupAt: _now());
      }
      return id;
    });
  }

  Future<String> _childFolder(String childId) async {
    final root = await ensureFolder();
    final map = jsonDecode(await repo.kv(_childFoldersKey) ?? '{}') as Map<String, dynamic>;
    final existing = map[childId] as String?;
    if (existing != null) return existing;
    final name = await childName(childId);
    final id = await _api((d) => _createFolder(d, name, root));
    map[childId] = id;
    await repo.setKv(_childFoldersKey, jsonEncode(map));
    return id;
  }

  // Queue --------------------------------------------------------------------

  @override
  Future<DriveRun> run() async {
    if (!auth.isConfigured || !await auth.isConnected()) return DriveRun.none;
    final uploads = await repo.pendingCount('drive_upload');
    if (!await _allowed()) return DriveRun('connected', pending: uploads);
    try {
      var uploaded = 0;
      for (final op in await repo.dueOps()) {
        if (op.op != 'drive_upload' && op.op != 'drive_delete') continue;
        try {
          if (op.op == 'drive_upload') {
            await _upload(op.ref);
            uploaded++;
          } else {
            await delete(op.ref);
          }
          await repo.removeOp(op.id);
        } on DriveException catch (e) {
          if (e.code == 'drive_folder_missing') {
            await repo.setKv(_folderKey, null);
            await repo.setKv(_childFoldersKey, null);
          }
          if (e.code == 'drive_auth') rethrow;
          await repo.failOp(op);
          if (e.code == 'drive_quota') rethrow;
        }
      }
      if (uploaded > 0) await repo.setKv(lastBackupKey, _now().toUtc().toIso8601String());
      await shareWithOtherAccounts();
      await _fetchMissing();
      final left = await repo.pendingCount('drive_upload');
      return DriveRun('connected', pending: left);
    } on DriveException catch (e) {
      AppLogger.warning('Momen Drive: ${e.code}', name: 'Momen');
      return DriveRun(
        e.code == 'drive_network' ? 'connected' : 'error',
        pending: await repo.pendingCount('drive_upload'),
        error: e.code,
      );
    }
  }

  String fileName(Moment m, MomentMedia x) {
    final id8 = m.id.replaceAll('-', '').substring(0, 8);
    return '${dateOnly(m.momentDate)}_${id8}_${x.n}.${x.extension}';
  }

  Future<void> _upload(String ref) async {
    final parts = ref.split(':');
    final m = await repo.moment(parts[0]);
    final n = int.parse(parts[1]);
    if (m == null || m.deleted) return;
    final x = (await repo.media(m.id)).where((e) => e.n == n).firstOrNull;
    final file = x == null ? null : media.fileFor(x);
    if (x == null || file == null || x.driveFileId != null) return;
    final folder = await _childFolder(m.childId);
    final mime = switch (x.kind) {
      'video' => 'video/mp4',
      'voice' => 'audio/mp4',
      _ => 'image/jpeg',
    };
    final id = await _api((d) async {
      final created = await d.files.create(
        drive.File(name: fileName(m, x), parents: [folder]),
        uploadMedia: drive.Media(file.openRead(), await file.length(), contentType: mime),
        $fields: 'id',
      );
      return created.id!;
    });
    await repo.setDriveFileId(m.id, n, id);
  }

  Future<void> delete(String fileId) => _api((d) async {
    try {
      await d.files.delete(fileId);
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status != 404) rethrow;
    }
  });

  Future<Uint8List> download(String fileId) => _api((d) async {
    final res = await d.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final out = BytesBuilder(copy: false);
    await for (final chunk in res.stream) {
      out.add(chunk);
    }
    return out.takeBytes();
  });

  /// Downloads one photo's original and thumbnail; null when it cannot be had.
  Future<MomentMedia?> fetchMedia(Moment m, MomentMedia x) async {
    final id = x.driveFileId;
    if (id == null || _failedDownloads.contains(id)) return null;
    try {
      final bytes = await download(id);
      final saved = await media.saveDownloaded(bytes, m.childId, m.id, x.n);
      final updated = x.copyWith(localPath: saved.path, thumbPath: saved.thumb, uploadState: 'done');
      await repo.updateMedia(updated);
      return updated;
    } on DriveException catch (e) {
      if (e.code != 'drive_network') _failedDownloads.add(id);
      return null;
    }
  }

  /// After a pull, on Wi-Fi: originals of the newest 30 moments that lack them.
  Future<void> _fetchMissing() async {
    final children = (await repo.countByChild()).keys;
    var budget = 30;
    for (final c in children) {
      for (final m in await repo.moments(c)) {
        if (budget <= 0) return;
        for (final x in await repo.media(m.id)) {
          if (x.kind != 'photo' || x.driveFileId == null) continue;
          if (media.fileFor(x) != null) continue;
          budget--;
          await fetchMedia(m, x);
        }
      }
    }
  }

  // Sharing ------------------------------------------------------------------

  /// On the folder owner's device: share with other parents' Google accounts.
  Future<void> shareWithOtherAccounts() async {
    if (!crossAccountRead) return;
    final link = await api.driveLink();
    final me = await keyring.deviceId();
    if (link == null || link.ownerDeviceId != me) return;
    final family = await keyring.keyFor((await keyring.currentVersion())!);
    if (family == null) return;
    final shared = {...link.sharedWith};
    final added = <Map<String, dynamic>>[];
    for (final dev in await api.devices()) {
      final ct = dev.driveAccountCt;
      if (dev.id == me || !dev.trusted || ct == null || shared.contains(dev.id)) continue;
      final email = await crypto.decryptShort(family, 'drive-account|${dev.id}', ct);
      await _api(
        (d) => d.permissions.create(
          drive.Permission(type: 'user', role: 'writer', emailAddress: email),
          link.folderId,
          sendNotificationEmail: false,
        ),
      );
      added.add({'device_id': dev.id, 'at': _now().toUtc().toIso8601String()});
    }
    if (added.isNotEmpty) {
      await api.putDriveLink(
        folderId: link.folderId,
        lastBackupAt: link.lastBackupAt,
        sharedWith: [
          for (final id in shared) {'device_id': id, 'at': _now().toUtc().toIso8601String()},
          ...added,
        ],
      );
    }
  }

  /// Stores this device's Google e-mail, encrypted, so the owner can share.
  Future<void> publishAccount(String email) async {
    final v = await keyring.currentVersion();
    final key = v == null ? null : await keyring.keyFor(v);
    if (key == null) return;
    final me = await keyring.deviceId();
    await api.setDriveAccount(await crypto.encryptShort(key, 'drive-account|$me', email));
  }

  // Key backup (appDataFolder) -------------------------------------------------

  Future<void> saveKeyBackup(String json) => _api((d) async {
    final list = await d.files.list(
      spaces: 'appDataFolder',
      q: "name='$keyBackupName'",
      $fields: 'files(id)',
    );
    final bytes = utf8.encode(json);
    final body = drive.Media(Stream.value(bytes), bytes.length, contentType: 'application/json');
    final existing = list.files?.firstOrNull?.id;
    if (existing != null) {
      await d.files.update(drive.File(), existing, uploadMedia: body);
    } else {
      await d.files.create(
        drive.File(name: keyBackupName, parents: ['appDataFolder']),
        uploadMedia: body,
      );
    }
  });

  Future<String?> readKeyBackup() => _api((d) async {
    final list = await d.files.list(
      spaces: 'appDataFolder',
      q: "name='$keyBackupName'",
      $fields: 'files(id)',
    );
    final id = list.files?.firstOrNull?.id;
    if (id == null) return null;
    final res = await d.files.get(id, downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
    final out = BytesBuilder(copy: false);
    await for (final c in res.stream) {
      out.add(c);
    }
    return utf8.decode(out.takeBytes());
  });

  /// Drive link of this account, cleared locally on disconnect.
  Future<void> forgetLocalState() async {
    await repo.setKv(_folderKey, null);
    await repo.setKv(_childFoldersKey, null);
  }

  Future<DateTime?> lastBackupAt() async =>
      DateTime.tryParse(await repo.kv(lastBackupKey) ?? '');

  Future<bool> hasKeyBackup() async {
    try {
      return (await readKeyBackup()) != null;
    } on DriveException {
      return false;
    }
  }

  /// For tests and the storage screen.
  static bool fileExists(String? path) => path != null && File(path).existsSync();
}
