import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_merge.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

enum SyncStatus { idle, syncing, error }

/// What the Drive queue did in one run.
class DriveRun {
  /// none | connected | error
  final String state;

  /// Files waiting (for the device row: "{n} foto menunggu Wi-Fi").
  final int pending;

  /// `drive_*` error code when [state] is `error`.
  final String? error;
  const DriveRun(this.state, {this.pending = 0, this.error});

  static const none = DriveRun('none');
}

/// Implemented by the Drive backup; the sync controller only needs this.
abstract class DriveQueue {
  Future<DriveRun> run();
}

class MomenSyncController extends ChangeNotifier with WidgetsBindingObserver {
  static const cursorKey = 'cursor';
  static const interval = Duration(minutes: 15);
  static const debounce = Duration(seconds: 2);

  final MomenApi api;
  final MomenRepository repo;
  final MomenKeyring keyring;
  final MomenCrypto crypto;
  final DriveQueue? drive;
  final bool Function() enabled;
  final DateTime Function() _now;

  /// Called with devices waiting for approval, after each run.
  final void Function(List<MomenDeviceInfo> pending)? onPendingDevices;

  /// Called after every run, e.g. to flush the analytics queue.
  final Future<void> Function()? onRunDone;

  SyncStatus status = SyncStatus.idle;
  String? errorCode;
  DateTime? lastSyncAt;
  int pendingUploads = 0;
  DriveRun lastDrive = DriveRun.none;

  bool _running = false;
  bool _again = false;
  Timer? _timer;
  Timer? _debounce;
  StreamSubscription<void>? _sub;
  bool _started = false;

  MomenSyncController({
    required this.api,
    required this.repo,
    required this.keyring,
    required this.crypto,
    required this.enabled,
    this.drive,
    this.onPendingDevices,
    this.onRunDone,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Starts the triggers; called once Momen is set up.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _sub = repo.changes.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(debounce, run);
    });
    _timer = Timer.periodic(interval, (_) => run());
    run();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _debounce?.cancel();
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) run();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  void _set(SyncStatus s, [String? code]) {
    status = s;
    errorCode = code;
    notifyListeners();
  }

  /// One run at a time; a request during a run schedules one more.
  Future<void> run() async {
    if (!enabled()) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _once();
      } while (_again);
    } finally {
      _running = false;
    }
  }

  Future<void> _once({bool resyncRound = false}) async {
    _set(SyncStatus.syncing);
    var result = 'ok';
    var resync = false;
    try {
      if (!await keyring.hasKeys()) await refreshKeys();
      if (!await keyring.hasKeys()) {
        _set(SyncStatus.idle);
        return;
      }
      await _push();
      await _pull();
      await _retryPending();
      if (drive != null) {
        lastDrive = await drive!.run();
      }
      pendingUploads = await repo.pendingCount('drive_upload');
      lastSyncAt = _now();
      _set(SyncStatus.idle);
    } on MomenDeviceBlocked catch (e) {
      result = 'server';
      _set(SyncStatus.error, e.code);
      return;
    } on DioException catch (e) {
      result = e.response == null ? 'network' : 'server';
      _set(SyncStatus.error, result);
    } on MomenApiException catch (_) {
      result = 'server';
      _set(SyncStatus.error, result);
    } on MomenCryptoException catch (_) {
      result = 'decrypt';
      _set(SyncStatus.error, result);
    } catch (e, st) {
      AppLogger.error('Momen sync failed', name: 'Momen', error: e, stackTrace: st);
      result = 'server';
      _set(SyncStatus.error, result);
    }
    try {
      final hb = await api.heartbeat(
        result: result == 'ok' && lastDrive.error != null ? lastDrive.error! : result,
        pendingUploads: pendingUploads,
        driveState: lastDrive.state,
        syncedAt: _now(),
      );
      resync = hb.resyncRequested;
      final devices = await api.devices();
      onPendingDevices?.call([for (final d in devices) if (d.pending) d]);
    } catch (_) {
      // Heartbeat is best effort.
    }
    if (resync && !resyncRound) {
      await repo.setKv(cursorKey, '0');
      await _once(resyncRound: true);
      return;
    }
    try {
      await onRunDone?.call();
    } catch (_) {}
  }

  /// Fetches this device's wrapped keys and opens them.
  Future<void> refreshKeys() async {
    final pair = await keyring.deviceKeyPair();
    for (final k in await api.keys()) {
      if (await keyring.keyFor(k.keyVersion) != null) continue;
      try {
        await keyring.putFamilyKey(
          k.keyVersion,
          await crypto.openSealed(k.wrapped, k.keyVersion, pair),
        );
      } on MomenCryptoException {
        // Not for this key pair (device re-registered): ignore.
      }
    }
  }

  // Push ---------------------------------------------------------------------

  Future<void> _push() async {
    for (final op in await repo.dueOps()) {
      if (op.op != 'put' && op.op != 'delete') continue;
      try {
        if (op.op == 'put') {
          await _putOne(op.ref);
          await _lockLetterIfPending(op.ref);
        } else {
          await _deleteOne(op.ref);
        }
        await repo.removeOp(op.id);
      } on MomenRecordGone {
        await repo.deleteLocal(op.ref);
        await repo.removeOp(op.id);
      } on DioException {
        await repo.failOp(op);
        rethrow;
      } on MomenApiException catch (e) {
        if (e.status != null && e.status! >= 400 && e.status! < 500 && e.status != 429) {
          // The server refuses this record for good: stop retrying it.
          AppLogger.warning('Momen record refused: ${e.code}', name: 'Momen');
          await repo.removeOp(op.id);
        } else {
          await repo.failOp(op);
          rethrow;
        }
      }
    }
  }

  Future<void> _putOne(String id) async {
    var m = await repo.moment(id);
    if (m == null || m.deleted) return;
    final version = await keyring.currentVersion();
    final key = version == null ? null : await keyring.keyFor(version);
    if (version == null || key == null) throw const MomenCryptoException('no key');
    final own = await keyring.authorLabel();
    for (var attempt = 0; attempt < 3; attempt++) {
      final enc = await crypto.encryptRecord(key, version, m!.id, m.kind, m.childId, m.bodyJson);
      try {
        final saved = await api.put(
          id: m.id,
          childId: m.childId,
          kind: m.kind,
          tag: m.tag,
          source: m.isLetter ? 'letter' : m.source,
          momentDate: m.momentDate,
          ciphertext: enc.ciphertext,
          nonce: enc.nonce,
          keyVersion: version,
          baseVersion: m.version,
        );
        final now = await repo.moment(id);
        await repo.setVersion(id, saved.version, dirty: now != null && now.updatedAt != m.updatedAt);
        return;
      } on MomenConflict catch (c) {
        final server = await decode(c.server);
        if (server == null) rethrow;
        if (m.isLetter || m.body == null || server.body == null) {
          await repo.applyRemote(server);
          return;
        }
        final merged = mergeMoments(
          m.body!,
          server.body!,
          otherAuthor: (own ?? AuthorLabel.bunda).other,
        );
        m = server.copyWith(body: merged, dirty: true);
        await repo.applyRemote(server.copyWith(body: merged));
        await repo.setVersion(id, server.version, dirty: true);
      }
    }
    // Still conflicting: stays dirty and is retried on the next run.
    throw const MomenApiException(409, 'VERSION_CONFLICT');
  }

  /// A sealed letter's open-date lock goes up once its record is on the server.
  Future<void> _lockLetterIfPending(String id) async {
    final raw = await repo.kv('letter_lock:$id');
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    await api.lockLetter(
      id,
      parseDateOnly(j['open_on'] as String),
      Uint8List.fromList(base64.decode(j['wrapped_key'] as String)),
      j['key_version'] as int,
    );
    await repo.setKv('letter_lock:$id', null);
  }

  Future<void> _deleteOne(String id) async {
    final m = await repo.moment(id);
    if (m == null) return;
    try {
      await api.deleteRecord(id, m.version);
    } on MomenRecordGone {
      // Already gone.
    } on MomenConflict catch (c) {
      await api.deleteRecord(id, c.server.version);
    }
    await repo.deleteLocal(id);
  }

  // Pull ---------------------------------------------------------------------

  /// Decrypts a record into a local [Moment]; null when no key fits yet.
  Future<Moment?> decode(RemoteRecord r) async {
    final key = await keyring.keyFor(r.keyVersion);
    if (key == null) return null;
    final json = await crypto.decryptRecord(
      key,
      r.keyVersion,
      r.id,
      r.kind,
      r.childId,
      r.nonce,
      r.ciphertext,
    );
    final map = jsonDecode(json) as Map<String, dynamic>;
    final letter = r.kind == 'letter';
    return Moment(
      id: r.id,
      childId: r.childId,
      kind: r.kind,
      tag: letter ? null : r.tag,
      source: r.source,
      momentDate: r.momentDate,
      body: letter ? null : MomentBody.fromJson(map),
      letter: letter ? LetterEnvelope.fromJson(map) : null,
      version: r.version,
      updatedAt: _now(),
    );
  }

  Future<void> _pull() async {
    var cursor = int.tryParse(await repo.kv(cursorKey) ?? '') ?? 0;
    final seen = <String>{};
    var full = false;
    var first = true;
    while (true) {
      final page = await api.pull(cursor);
      if (first && page.fullResync) full = true;
      first = false;
      for (final r in page.records) {
        seen.add(r.id);
        await _apply(r);
      }
      cursor = page.nextCursor;
      await repo.setKv(cursorKey, '$cursor');
      if (!page.hasMore) break;
    }
    if (full) {
      for (final id in await repo.allIds()) {
        if (!seen.contains(id)) await repo.deleteLocal(id);
      }
    }
  }

  Future<void> _apply(RemoteRecord r) async {
    if (r.deleted) {
      await repo.deleteLocal(r.id);
      return;
    }
    final remote = await _tryDecode(r);
    if (remote == null) return;
    final local = await repo.moment(r.id);
    if (local != null && local.dirty && !local.isLetter && local.body != null && remote.body != null) {
      final own = await keyring.authorLabel();
      final merged = mergeMoments(local.body!, remote.body!, otherAuthor: (own ?? AuthorLabel.bunda).other);
      await repo.applyRemote(remote.copyWith(body: merged));
      await repo.setVersion(r.id, r.version, dirty: true);
      await repo.enqueue('put', r.id);
      return;
    }
    if (local != null && local.dirty && local.version > r.version) return;
    await repo.applyRemote(remote);
  }

  Future<Moment?> _tryDecode(RemoteRecord r) async {
    try {
      final m = await decode(r);
      if (m == null) await repo.putPending(r.id, jsonEncode(r.toJson()));
      return m;
    } on MomenCryptoException {
      await repo.putPending(r.id, jsonEncode(r.toJson()));
      return null;
    }
  }

  Future<void> _retryPending() async {
    final pending = await repo.pending();
    if (pending.isEmpty) return;
    await refreshKeys();
    for (final e in pending.entries) {
      final r = RemoteRecord.fromJson(jsonDecode(e.value) as Map<String, dynamic>);
      final m = await decode(r).catchError((_) => null);
      if (m != null) {
        await repo.dropPending(e.key);
        await _apply(r);
      }
    }
  }
}
