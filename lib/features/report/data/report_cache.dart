import 'dart:convert';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/report/data/play_event_queue.dart';

import 'package:shared_preferences/shared_preferences.dart';

/// The weekly reports last seen, so Tumbuh opens offline.
class ReportCache {
  static const _prefix = 'report_cache_v1:';
  static const _keep = 12;

  Future<void> save(
    String childId,
    String week,
    Map<String, dynamic> json, {
    required bool current,
    required DateTime now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final value = jsonEncode({'savedAt': now.toIso8601String(), 'json': json});
    await prefs.setString('$_prefix$childId:$week', value);
    if (current) await prefs.setString('$_prefix$childId:current', value);
    final dated =
        prefs
            .getKeys()
            .where((k) => k.startsWith(_prefix) && !k.endsWith(':current'))
            .toList()
          ..sort((a, b) => a.split(':').last.compareTo(b.split(':').last));
    for (var i = 0; i < dated.length - _keep; i++) {
      await prefs.remove(dated[i]);
    }
  }

  /// The saved report for [week] (null: the current one), if any.
  Future<({Map<String, dynamic> json, DateTime savedAt})?> read(
    String childId,
    String? week,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefix$childId:${week ?? 'current'}');
    if (raw == null) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (
      json: map['json'] as Map<String, dynamic>,
      savedAt: DateTime.parse(map['savedAt'] as String),
    );
  }

  Future<void> wipe() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
      await prefs.remove(k);
    }
  }
}

/// After account deletion: cached reports and unsent play time leave the phone.
Future<void> wipeReportData() async {
  try {
    await ReportCache().wipe();
    await PlayEventQueue().clear();
  } catch (e) {
    AppLogger.warning('Report data not removed', name: 'Report', error: e);
  }
}
