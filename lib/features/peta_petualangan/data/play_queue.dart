import 'dart:async';
import 'dart:convert';

import 'package:arunika_app/core/logger/app_logger.dart';

import 'pp_api.dart';
import 'pp_db.dart';
import 'pp_models.dart';
import 'trophy_sink.dart';

/// Play tracking calls made offline, replayed in order. Play ids are minted
/// here, so a call sent twice changes nothing (S20).
class PlayQueue {
  static const _key = 'play_queue';

  final PpDb db;
  final PpApi api;
  final TrophySink trophies;

  /// False while the account is unknown; wipes what another account queued.
  final Future<bool> Function()? claim;

  /// Deletes the offline copy of a share that may not be played.
  final Future<void> Function(String shareId)? purgeShare;

  final _gone = StreamController<(String, String)>.broadcast();
  Future<void> _queue = Future.value();

  PlayQueue({
    required this.db,
    required this.api,
    required this.trophies,
    this.claim,
    this.purgeShare,
  });

  /// `(shareId, code)` of a play start refused because the share ended or is
  /// paused.
  Stream<(String, String)> get gone => _gone.stream;

  Future<List<Json>> pending() async {
    final raw = await db.kv(_key);
    if (raw == null) return [];
    return [for (final e in jsonDecode(raw) as List) asJson(e)];
  }

  Future<void> _save(List<Json> entries) =>
      db.setKv(_key, entries.isEmpty ? null : jsonEncode(entries));

  Future<T> _serial<T>(Future<T> Function() work) {
    final done = _queue.then((_) => work());
    _queue = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<void> _add(Json entry) async {
    await _serial(() async => _save([...await pending(), entry]));
  }

  /// A new play of an own hunt ([huntId]) or a received one ([shareId]).
  Future<void> start({
    String? huntId,
    String? shareId,
    required String playId,
    String? childId,
    required DateTime at,
  }) => _add({
    'type': 'start',
    'play_id': playId,
    'hunt_id': huntId,
    'share_id': shareId,
    'body': {
      'id': playId,
      'child_id': childId,
      'started_at': at.toUtc().toIso8601String(),
    },
  });

  Future<void> progress(String playId, int found, DateTime at) => _add({
    'type': 'progress',
    'play_id': playId,
    'body': {'found': found, 'at': at.toUtc().toIso8601String()},
  });

  Future<void> finish(
    String playId, {
    required int found,
    required DateTime at,
    required int durationSeconds,
    required bool crossedLayers,
  }) => _add({
    'type': 'finish',
    'play_id': playId,
    'body': {
      'found': found,
      'finished_at': at.toUtc().toIso8601String(),
      'duration_s': durationSeconds.clamp(0, 86400),
      'crossed_layers': crossedLayers,
    },
  });

  Future<void> _send(Json entry) async {
    final body = asJson(entry['body']);
    final playId = entry['play_id'] as String;
    switch (entry['type']) {
      case 'start':
        final share = entry['share_id'] as String?;
        if (share != null) {
          await api.startSharePlay(share, body);
        } else {
          await api.startPlay(entry['hunt_id'] as String, body);
        }
      case 'progress':
        await api.progress(playId, body);
      case 'finish':
        final trophy = await api.finish(playId, body);
        if (trophy != null) await trophies.merge([trophy]);
    }
  }

  /// Sends what is waiting, stopping at the first failure worth retrying.
  Future<void> flush() => _serial(() async {
    if (claim != null && !await claim!()) return;
    final entries = await pending();
    final dead = <String>{};
    while (entries.isNotEmpty) {
      final entry = entries.first;
      final playId = entry['play_id'] as String;
      if (!dead.contains(playId)) {
        try {
          await _send(entry);
        } on PpApiError catch (e) {
          if (e.transient) return;
          // Refused for good; later calls for a play that never started are
          // dropped too.
          AppLogger.warning('Play call dropped: ${e.code}', name: 'PpPlay');
          if (entry['type'] == 'start') {
            dead.add(playId);
            final share = entry['share_id'] as String?;
            if (share != null &&
                (e.status == 410 || e.code == 'SHARE_NOT_FOUND')) {
              await purgeShare?.call(share);
              _gone.add((share, e.code));
            }
          }
        }
      }
      entries.removeAt(0);
      await _save(entries);
    }
  });
}
