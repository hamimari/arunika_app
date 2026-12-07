import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'pp_api.dart';
import 'pp_db.dart';
import 'pp_models.dart';
import 'pp_pack.dart';

export 'pp_pack.dart';

/// Downloads, checks and keeps component packs (design D-PACK). The newest two
/// downloaded versions are kept besides the bundled version 0.
class PackCache {
  static const bundledAsset = 'assets/pp/pack_bundled.zip';
  static const throttle = Duration(hours: 6);
  static const _checkedKey = 'pack_checked_at';

  final PpApi api;
  final PpDb db;
  final Future<Directory> Function() root;
  final AssetBundle? bundle;
  final Future<bool> Function() onWifi;
  final DateTime Function() clock;
  PpPack? _current;

  PackCache({
    required this.api,
    required this.db,
    Future<Directory> Function()? root,
    this.bundle,
    Future<bool> Function()? onWifi,
    this.clock = DateTime.now,
  }) : root = root ?? _defaultRoot,
       onWifi = onWifi ?? _wifi;

  static Future<Directory> _defaultRoot() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'pp_packs'),
  );

  static Future<bool> _wifi() async {
    try {
      final result = await Connectivity().checkConnectivity();
      return result.contains(ConnectivityResult.wifi) ||
          result.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return false;
    }
  }

  /// Installed versions on disk, newest first.
  Future<List<int>> versions() async {
    final dir = await root();
    if (!await dir.exists()) return [];
    final out = <int>[];
    await for (final entry in dir.list()) {
      final match = RegExp(r'^v(\d+)$').firstMatch(p.basename(entry.path));
      if (entry is Directory && match != null) {
        out.add(int.parse(match[1]!));
      }
    }
    return out..sort((a, b) => b.compareTo(a));
  }

  Future<PpPack?> _read(int version) async {
    try {
      final dir = Directory(p.join((await root()).path, 'v$version'));
      final manifest = asJson(
        jsonDecode(
          await File(p.join(dir.path, 'manifest.json')).readAsString(),
        ),
      );
      return PpPack.fromManifest(manifest, (id) {
        // Ids also come from map documents, a friend's included.
        if (!isPackId(id)) return null;
        final file = File(p.join(dir.path, 'svg', '$id.svg'));
        return file.existsSync() ? file.readAsBytesSync() : null;
      });
    } catch (e) {
      AppLogger.warning('Pack v$version unreadable', name: 'PpPack', error: e);
      return null;
    }
  }

  /// The newest installed pack, installing the bundled one on first use so
  /// drawing works offline from the first launch.
  Future<PpPack> current() async {
    if (_current != null) return _current!;
    for (final version in await versions()) {
      final pack = await _read(version);
      if (pack != null) return _current = pack;
    }
    final data = await (bundle ?? rootBundle).load(bundledAsset);
    await install(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return _current = (await _read((await versions()).first))!;
  }

  /// Checks and writes a pack. Nothing changes when it is refused.
  Future<int> install(Uint8List zip) async {
    final pack = await compute(checkPack, zip);
    final dir = await root();
    await dir.create(recursive: true);
    final target = Directory(p.join(dir.path, 'v${pack.version}'));
    final temp = Directory(p.join(dir.path, 'v${pack.version}.tmp'));
    if (await temp.exists()) await temp.delete(recursive: true);
    await Directory(p.join(temp.path, 'svg')).create(recursive: true);
    // Paths come from the validated ids, never from the zip entry names.
    for (final entry in pack.svg.entries) {
      await File(
        p.join(temp.path, 'svg', '${entry.key}.svg'),
      ).writeAsBytes(entry.value);
    }
    await File(
      p.join(temp.path, 'manifest.json'),
    ).writeAsString(jsonEncode(pack.manifest));
    if (await target.exists()) await target.delete(recursive: true);
    await temp.rename(target.path);
    _current = null;
    await _prune();
    return pack.version;
  }

  Future<void> _prune() async {
    final dir = await root();
    final downloaded = (await versions()).where((v) => v > 0).toList();
    for (final version in downloaded.skip(2)) {
      await Directory(p.join(dir.path, 'v$version')).delete(recursive: true);
    }
  }

  /// Fetches a newer published pack: on Wi-Fi, or on any network when
  /// [needed] because an open map uses a component this phone lacks. Checks at
  /// most every 6 hours unless [force].
  Future<bool> check({bool force = false, bool needed = false}) async {
    try {
      final last = DateTime.tryParse(await db.kv(_checkedKey) ?? '');
      if (!force &&
          !needed &&
          last != null &&
          clock().difference(last) < throttle) {
        return false;
      }
      final info = await api.latestPack();
      await db.setKv(_checkedKey, clock().toIso8601String());
      if (info == null) return false;
      if (info.version <= (await current()).version) return false;
      if (!needed && !await onWifi()) {
        // Try again on the next trigger rather than in six hours.
        await db.setKv(_checkedKey, null);
        return false;
      }
      await downloadAndInstall(info);
      return true;
    } on PpApiError catch (e) {
      AppLogger.warning('Pack check failed: ${e.code}', name: 'PpPack');
      return false;
    } on PackRejected catch (e) {
      AppLogger.warning('Pack refused: ${e.reason}', name: 'PpPack');
      return false;
    }
  }

  /// Size and SHA-256 are verified before the zip is opened.
  Future<void> downloadAndInstall(PpPackInfo info) async {
    if (info.sizeBytes > PackLimits.zipBytes) {
      throw const PackRejected('too_large');
    }
    final bytes = await api.download(info.url, max: PackLimits.zipBytes);
    if (bytes.length != info.sizeBytes) {
      throw const PackRejected('size_mismatch');
    }
    if (sha256.convert(bytes).toString() != info.sha256) {
      throw const PackRejected('hash_mismatch');
    }
    final pack = await compute(checkPack, bytes);
    if (pack.version != info.version) {
      throw const PackRejected('version_mismatch');
    }
    await install(bytes);
  }

  /// Removes every downloaded pack; the bundled one is reinstalled on use.
  Future<void> wipe() async {
    final dir = await root();
    if (await dir.exists()) await dir.delete(recursive: true);
    _current = null;
  }
}
