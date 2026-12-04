import 'dart:ui' show PlatformDispatcher;

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/utils/uuid.dart';
import 'package:arunika_app/features/report/data/play_event_queue.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This install's random id, so the report can say "HP ini".
Future<String> reportDeviceId() async {
  final prefs = await SharedPreferences.getInstance();
  var id = prefs.getString('report_device_id');
  if (id == null) {
    id = uuidV4();
    await prefs.setString('report_device_id', id);
  }
  return id;
}

String _deviceKind() {
  final views = PlatformDispatcher.instance.views;
  if (views.isEmpty) return 'phone';
  final v = views.first;
  return v.physicalSize.shortestSide / v.devicePixelRatio >= 600
      ? 'tablet'
      : 'phone';
}

String _isoWithOffset(DateTime t) {
  final offset = t.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final h = offset.inHours.abs().toString().padLeft(2, '0');
  final m = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
  return '${t.toIso8601String().split('.').first}$sign$h:$m';
}

/// Foreground time per feature. Only the innermost open feature is timed.
class PlayTimeTracker with WidgetsBindingObserver {
  static const minSeconds = 5;
  static const maxSeconds = 3600;

  final PlayEventQueue queue;
  final bool Function() enabled;
  final Future<String?> Function() childId;
  final Future<void> Function(String, List<Map<String, dynamic>>) send;
  final DateTime Function() _now;

  final List<String> _stack = [];
  DateTime? _since;
  Future<void> _saving = Future.value();

  PlayTimeTracker({
    required this.queue,
    required this.enabled,
    required this.childId,
    required this.send,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Completes once closed segments are queued.
  Future<void> get saved => _saving;

  void enter(String feature) {
    _close();
    _stack.add(feature);
    _since = _now();
  }

  void exit(String feature) {
    final i = _stack.lastIndexOf(feature);
    if (i < 0) return;
    final wasTop = i == _stack.length - 1;
    if (wasTop) _close();
    _stack.removeAt(i);
    if (wasTop && _stack.isNotEmpty) _since = _now();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_stack.isNotEmpty) _since ??= _now();
      flush();
    } else {
      _close();
    }
  }

  void _close() {
    final since = _since;
    _since = null;
    if (since == null || _stack.isEmpty || !enabled()) return;
    var seconds = _now().difference(since).inSeconds;
    if (seconds < minSeconds) return;
    final feature = _stack.last;
    _saving = _saving.then((_) => _save(feature, since, seconds));
  }

  Future<void> _save(String feature, DateTime start, int seconds) async {
    try {
      final child = await childId();
      if (child == null) return;
      final device = await reportDeviceId();
      var at = start;
      var left = seconds;
      while (left > 0) {
        final chunk = left > maxSeconds ? maxSeconds : left;
        await queue.add(child, {
          'id': uuidV4(),
          'device_id': device,
          'device_kind': _deviceKind(),
          'feature': feature,
          'kind': 'session',
          'started_at': _isoWithOffset(at),
          'duration_s': chunk,
        });
        at = at.add(Duration(seconds: chunk));
        left -= chunk;
      }
    } catch (e) {
      AppLogger.warning('Play time not saved', name: 'Report', error: e);
    }
  }

  /// Best effort upload.
  Future<void> flush() async {
    if (!enabled()) return;
    try {
      await _saving;
      await queue.flush(send);
    } catch (e) {
      AppLogger.warning('Play time not sent', name: 'Report', error: e);
    }
  }
}
