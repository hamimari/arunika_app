import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Play sessions waiting to be uploaded. They carry no content.
class PlayEventQueue {
  static const key = 'report_play_events_v1';
  static const cap = 2000;
  static const batch = 200;

  Future<void> _last = Future.value();
  Future<void>? _flushing;

  /// Runs [f] after any earlier read-modify-write.
  Future<T> _locked<T>(Future<T> Function() f) {
    final next = _last.then((_) => f());
    _last = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<List<Map<String, dynamic>>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return [];
    return [for (final e in jsonDecode(raw) as List) e as Map<String, dynamic>];
  }

  Future<void> _write(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(rows));
  }

  Future<void> add(String childId, Map<String, dynamic> event) => _locked(
    () async {
      final rows = await all()
        ..add({'child_id': childId, 'event': event});
      await _write(rows.length > cap ? rows.sublist(rows.length - cap) : rows);
    },
  );

  Future<void> clear() => _locked(() => _write([]));

  /// Uploads everything; one flush at a time. What the server answered for
  /// (stored, duplicate or rejected) leaves the queue; network and server
  /// errors keep it.
  Future<void> flush(
    Future<void> Function(String childId, List<Map<String, dynamic>> events)
    send,
  ) => _flushing ??= _flush(send).whenComplete(() => _flushing = null);

  Future<void> _flush(
    Future<void> Function(String, List<Map<String, dynamic>>) send,
  ) async {
    final byChild = <String, List<Map<String, dynamic>>>{};
    for (final row in await all()) {
      byChild
          .putIfAbsent('${row['child_id']}', () => [])
          .add(row['event'] as Map<String, dynamic>);
    }
    for (final entry in byChild.entries) {
      for (var i = 0; i < entry.value.length; i += batch) {
        final chunk = entry.value.skip(i).take(batch).toList();
        try {
          await send(entry.key, chunk);
        } on DioException catch (e) {
          // 404: the child is gone, so these can never be stored.
          if (e.response?.statusCode != 404) return;
        }
        final done = {for (final e in chunk) e['id']};
        await _locked(() async {
          await _write([
            for (final row in await all())
              if (!done.contains((row['event'] as Map)['id'])) row,
          ]);
        });
      }
    }
  }
}
