import 'dart:convert';

import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Usage counters waiting to be uploaded: enum-only events, no content.
class MomenEventQueue {
  static const key = 'momen_events_queue';
  static const cap = 500;
  static const batch = 100;

  final DateTime Function() _now;
  Future<void> _last = Future.value();

  MomenEventQueue({DateTime Function()? now}) : _now = now ?? DateTime.now;

  Future<T> _locked<T>(Future<T> Function() f) {
    final next = _last.then((_) => f());
    _last = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<List<Map<String, dynamic>>> all() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return [];
    return [for (final e in jsonDecode(raw) as List) (e as Map).cast<String, dynamic>()];
  }

  Future<void> _write(List<Map<String, dynamic>> rows) async =>
      (await SharedPreferences.getInstance()).setString(key, jsonEncode(rows));

  Future<void> add(String event, [Map<String, Object?> props = const {}]) => _locked(() async {
    final rows = await all()
      ..add({'event': event, 'props': props, 'at': _now().toUtc().toIso8601String()});
    await _write(rows.length > cap ? rows.sublist(rows.length - cap) : rows);
  });

  /// Sends in batches of [batch]; a failed batch stays queued.
  Future<void> flush(MomenApi api) => _locked(() async {
    var rows = await all();
    while (rows.isNotEmpty) {
      final chunk = rows.take(batch).toList();
      try {
        await api.events(chunk);
      } catch (_) {
        return;
      }
      rows = rows.sublist(chunk.length);
      await _write(rows);
    }
  });
}
