import 'dart:math';
import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_api.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_storage.dart';
import 'package:dio/dio.dart';

/// The free hunt is used up, or the level needs Akses Premium (402).
class BhPaywallException implements Exception {
  /// `quota` or `premium`.
  final String reason;
  const BhPaywallException(this.reason);
}

/// Something needs a connection and there is none, or the server failed.
class BhUnavailableException implements Exception {
  const BhUnavailableException();
}

bool _noAnswer(DioException e) => e.response == null;

BhPaywallException? _paywall(DioException e) {
  if (e.response?.statusCode != 402) return null;
  final data = e.response?.data;
  return BhPaywallException(
    data is Map ? '${data['reason'] ?? 'premium'}' : 'premium',
  );
}

/// A random UUID v4, so hunts and checks made offline replay idempotently.
String bhUuid([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// The Asia/Jakarta calendar day, which is the quota's day.
String bhJakartaDay(DateTime now) => now
    .toUtc()
    .add(const Duration(hours: 7))
    .toIso8601String()
    .substring(0, 10);

/// Berburu Huruf for one device: online first, queued when offline.
class BhRepository {
  final BhApi api;
  final BhStorage storage;
  final DateTime Function() _now;

  BhRepository(this.api, this.storage, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  BhPack? _pack;
  Future<void>? _flushing;

  // ─── pack ─────────────────────────────────────────────────────────────────

  Future<BhPack> cachedPack() async {
    if (_pack != null) return _pack!;
    final raw = await storage.readJson('pack.json');
    if (raw is Map<String, dynamic>) {
      _pack = BhPack.fromJson(raw['body'] as Map<String, dynamic>);
    }
    return _pack ?? const BhPack();
  }

  /// Refreshes the pack by ETag; keeps the cached one when offline.
  Future<BhPack> syncPack() async {
    final raw = await storage.readJson('pack.json');
    final etag = raw is Map<String, dynamic> ? raw['etag'] as String? : null;
    try {
      final res = await api.fetchPack(etag: etag);
      if (res.body != null) {
        await storage.writeJson('pack.json', {
          'etag': res.etag,
          'body': res.body,
        });
        _pack = BhPack.fromJson(res.body!);
      }
    } on DioException catch (e) {
      AppLogger.warning('Pack not refreshed', name: 'Berburu', error: e);
    }
    return cachedPack();
  }

  // ─── quota and hunts ──────────────────────────────────────────────────────

  Future<BhQuota> quota(String childId) async {
    try {
      final q = BhQuota.fromJson(await api.quota(childId));
      await storage.writeJson('quota-$childId.json', q.toJson());
      return q;
    } on DioException catch (e) {
      AppLogger.warning('Quota from cache', name: 'Berburu', error: e);
      final raw = await storage.readJson('quota-$childId.json');
      return raw is Map<String, dynamic>
          ? BhQuota.fromJson(raw)
          : const BhQuota(remaining: 0);
    }
  }

  /// Starts a hunt. Offline, a premium child always may (levels 1 and 3) and
  /// a free child may once with today's signed token.
  Future<BhHunt> startHunt(
    String childId, {
    required String letter,
    int level = 1,
  }) async {
    await flush(childId);
    try {
      return BhHunt.fromJson(
        await api.startHunt(childId, {'letter': letter, 'level': level}),
      );
    } on DioException catch (e) {
      final wall = _paywall(e);
      if (wall != null) throw wall;
      if (!_noAnswer(e)) throw const BhUnavailableException();
    }
    return _startOffline(childId, letter, level);
  }

  Future<BhHunt> _startOffline(String childId, String letter, int level) async {
    // Level 2 needs the server's syllable.
    if (level == 2) throw const BhUnavailableException();
    final raw = await storage.readJson('quota-$childId.json');
    final q = raw is Map<String, dynamic> ? BhQuota.fromJson(raw) : null;
    if (q == null) throw const BhUnavailableException();
    final today = bhJakartaDay(_now());
    var token = '';
    if (!q.premium) {
      if (level != 1) throw const BhPaywallException('premium');
      final used = await storage.readJson('offline-day-$childId.json');
      final usedToday = used is Map && used['day'] == today;
      if (usedToday || q.offlineTokenDay != today || q.remaining == 0) {
        throw const BhPaywallException('quota');
      }
      token = q.offlineToken;
      await storage.writeJson('offline-day-$childId.json', {'day': today});
    }
    final hunt = BhHunt(
      id: bhUuid(),
      letter: letter,
      level: level,
      offline: true,
    );
    await _enqueue(childId, {
      'type': 'hunt',
      'body': {
        'id': hunt.id,
        'letter': letter,
        'level': level,
        'started_at': _now().toUtc().toIso8601String(),
        if (token.isNotEmpty) 'offline_token': token,
      },
    });
    return hunt;
  }

  // ─── checks ───────────────────────────────────────────────────────────────

  /// Asks the server model. Null when it is unsure, rate limited or
  /// unreachable, which all mean "use the picker".
  Future<({int wordId, double confidence})?> serverCheck(
    String childId,
    String huntId,
    Uint8List jpeg,
    List<int> candidates,
  ) async {
    try {
      // The hunt must exist on the server before its photo can be checked.
      await flush(childId);
      final res = await api.serverCheck(childId, huntId, jpeg, candidates);
      final id = (res['word_id'] as num?)?.toInt();
      if (id == null) return null;
      return (
        wordId: id,
        confidence: (res['confidence'] as num?)?.toDouble() ?? 0,
      );
    } on DioException catch (e) {
      AppLogger.warning('Server check skipped', name: 'Berburu', error: e);
      return null;
    }
  }

  /// Records a finished check (queued first, so it survives being offline).
  /// Replaying the same [id] with [built] marks the word as built.
  Future<void> recordCheck(
    String childId, {
    required String id,
    required String huntId,
    required String source,
    int? wordId,
    double? confidence,
    bool built = false,
    List<String> unmatchedLabels = const [],
    int latencyMs = 0,
  }) async {
    await _enqueue(childId, {
      'type': 'check',
      'body': {
        'id': id,
        'hunt_id': huntId,
        'source': source,
        'word_id': ?wordId,
        'confidence': ?confidence,
        if (built) 'built': true,
        'unmatched_labels': unmatchedLabels,
        'latency_ms': latencyMs,
        'created_at': _now().toUtc().toIso8601String(),
      },
    });
    await flush(childId);
  }

  Future<void> report(String childId, String checkId, int? actualWordId) async {
    await _enqueue(childId, {
      'type': 'report',
      'body': {'check_id': checkId, 'actual_word_id': actualWordId},
    });
    await flush(childId);
  }

  // ─── sync queue ───────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> pending(String childId) async {
    final raw = await storage.readJson('queue-$childId.json');
    return raw is List ? raw.cast<Map<String, dynamic>>() : [];
  }

  /// Serializes queue file updates, so an operation added while another is
  /// being sent is never overwritten.
  Future<void> _queueWrite = Future.value();

  Future<void> _updateQueue(
    String childId,
    List<Map<String, dynamic>> Function(List<Map<String, dynamic>>) change,
  ) {
    final next = _queueWrite.then(
      (_) async => storage.writeJson(
        'queue-$childId.json',
        change(await pending(childId)),
      ),
    );
    _queueWrite = next.catchError((_) {});
    return next;
  }

  Future<void> _enqueue(String childId, Map<String, dynamic> op) =>
      _updateQueue(childId, (q) => [...q, op]);

  /// Sends queued work in order. Stops when there is no answer; drops an
  /// operation the server refuses for good.
  Future<void> flush(String childId) async {
    // A flush already running may have passed the end of the queue.
    while (_flushing != null) {
      await _flushing;
    }
    await (_flushing = _flush(childId).whenComplete(() => _flushing = null));
  }

  Future<void> _flush(String childId) async {
    var queue = await pending(childId);
    while (queue.isNotEmpty) {
      final op = queue.first;
      final body = op['body'] as Map<String, dynamic>;
      try {
        switch (op['type']) {
          case 'hunt':
            await api.startHunt(childId, body);
          case 'check':
            await api.recordCheck(childId, body);
          case 'report':
            await api.report(
              childId,
              body['check_id'] as String,
              (body['actual_word_id'] as num?)?.toInt(),
            );
          case 'kamus':
            await api.syncKamus(childId, [body]);
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == null || status >= 500 || status == 401) return;
        AppLogger.warning('Dropped queued op', name: 'Berburu', error: e);
      }
      // Only appends happen meanwhile, so the sent one is still first.
      await _updateQueue(childId, (q) => q.sublist(1));
      queue = await pending(childId);
    }
  }

  // ─── kamus ────────────────────────────────────────────────────────────────

  Future<List<BhKamusEntry>> localKamus(String childId) async {
    final raw = await storage.readJson('kamus-$childId.json');
    return [
      for (final e in raw is List ? raw : const [])
        BhKamusEntry.fromJson(e as Map<String, dynamic>),
    ];
  }

  Future<void> _writeKamus(String childId, List<BhKamusEntry> entries) =>
      storage.writeJson('kamus-$childId.json', [
        for (final e in entries) e.toJson(),
      ]);

  /// Local entries merged with the server's metadata (photos stay local).
  Future<List<BhKamusEntry>> kamus(String childId) async {
    await flush(childId);
    final byId = {for (final e in await localKamus(childId)) e.wordId: e};
    try {
      for (final raw in await api.kamus(childId)) {
        final remote = BhKamusEntry.fromJson(raw as Map<String, dynamic>);
        final local = byId[remote.wordId];
        byId[remote.wordId] = local == null
            ? remote
            : remote.copyWith(
                photoPath: local.photoPath,
                count: max(local.count, remote.count),
              );
      }
      await _writeKamus(childId, byId.values.toList());
    } on DioException catch (e) {
      AppLogger.warning('Kamus from device only', name: 'Berburu', error: e);
    }
    return byId.values.toList()..sort(
      (a, b) => a.letter == b.letter
          ? a.firstAt.compareTo(b.firstAt)
          : a.letter.compareTo(b.letter),
    );
  }

  Future<void> saveToKamus(
    String childId,
    BhWord word, {
    String? photoPath,
  }) async {
    if (word.unsafe) return;
    final entries = await localKamus(childId);
    final i = entries.indexWhere((e) => e.wordId == word.id);
    final stored = photoPath == null
        ? null
        : await storage.savePhoto(childId, word.id, photoPath);
    final BhKamusEntry entry;
    if (i < 0) {
      entry = BhKamusEntry(
        wordId: word.id,
        word: word.word,
        letter: word.letter,
        syllables: word.syllables,
        english: word.english,
        firstAt: _now(),
        photoPath: stored,
      );
      entries.add(entry);
    } else {
      entry = entries[i].copyWith(
        count: entries[i].count + 1,
        photoPath: stored,
      );
      entries[i] = entry;
    }
    await _writeKamus(childId, entries);
    await _enqueue(childId, {
      'type': 'kamus',
      'body': {
        'word_id': word.id,
        'first_at': entry.firstAt.toUtc().toIso8601String(),
        'count': entry.count,
      },
    });
    await flush(childId);
  }

  /// Removes the photos only; the words stay in the Kamus.
  Future<void> deletePhotos(String childId) async {
    await storage.deletePhotos(childId);
    await _writeKamus(childId, [
      for (final e in await localKamus(childId))
        BhKamusEntry.fromJson(e.toJson()..remove('photo_path')),
    ]);
  }

  /// The parent's settings: the level a mission opens at, and English.
  Future<({int level, bool english})> settings(String childId) async {
    final raw = await storage.readJson('settings-$childId.json');
    final map = raw is Map ? raw : const {};
    return (
      level: (map['level'] as num?)?.toInt() ?? 1,
      english: map['english'] as bool? ?? true,
    );
  }

  Future<void> saveSettings(
    String childId, {
    required int level,
    required bool english,
  }) => storage.writeJson('settings-$childId.json', {
    'level': level,
    'english': english,
  });

  /// After account deletion: photos, words and queued work leave the phone.
  Future<void> wipe() async {
    try {
      await storage.deleteAll();
      _pack = null;
    } catch (e) {
      AppLogger.warning('Berburu data not removed', name: 'Berburu', error: e);
    }
  }

  /// Throws [BhPaywallException] unless the account may export the PDF.
  Future<void> authorizeExport(String childId) async {
    try {
      await api.authorizeExport(childId);
    } on DioException catch (e) {
      throw _paywall(e) ?? const BhUnavailableException();
    }
  }

  Future<BhReport> parentReport(String childId) async {
    try {
      await flush(childId);
      return BhReport.fromJson(await api.parentReport(childId));
    } on DioException {
      throw const BhUnavailableException();
    }
  }
}
