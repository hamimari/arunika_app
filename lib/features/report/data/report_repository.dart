import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/data/report_api.dart';
import 'package:arunika_app/features/report/data/report_cache.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:dio/dio.dart';

/// The report could not be fetched and nothing is cached.
class ReportUnavailableException implements Exception {
  const ReportUnavailableException();
}

class WeeklyResult {
  final LearningReport report;
  final bool offline;
  final DateTime? savedAt;

  const WeeklyResult(this.report, {this.offline = false, this.savedAt});
}

class ReportRepository {
  final ReportApi api;
  final ReportCache cache;
  final Future<String?> Function() childId;
  final PlayTimeTracker? tracker;
  final DateTime Function() _now;

  ReportRepository({
    required this.api,
    required this.childId,
    ReportCache? cache,
    this.tracker,
    DateTime Function()? now,
  }) : cache = cache ?? ReportCache(),
       _now = now ?? DateTime.now;

  Future<String> _child() async {
    final id = await childId();
    if (id == null) throw const ReportUnavailableException();
    return id;
  }

  Future<WeeklyResult> loadWeekly([String? week]) async {
    final child = await _child();
    // So today's play is counted; never holds the page back for long.
    try {
      await tracker?.flush().timeout(const Duration(seconds: 3));
    } catch (_) {}
    try {
      final json = await api.weekly(child, week: week);
      final report = LearningReport.fromJson(json);
      await cache.save(
        child,
        report.week,
        json,
        current: report.isCurrent,
        now: _now(),
      );
      return WeeklyResult(report);
    } on DioException catch (e) {
      if (e.response != null) rethrow;
      final saved = await cache.read(child, week);
      if (saved == null) throw const ReportUnavailableException();
      return WeeklyResult(
        LearningReport.fromJson(saved.json),
        offline: true,
        savedAt: saved.savedAt,
      );
    }
  }

  Future<HurufReport> huruf([String? week]) async =>
      HurufReport.fromJson(await api.huruf(await _child(), week: week));

  Future<AngkaWeekReport> angka([String? week]) async =>
      AngkaWeekReport.fromJson(
        await api.angka(await _child(), week: week),
        isCurrentWeek: week == null || week == isoWeek(_now()),
      );
}

/// "2026-W47" for the WIB week [now] falls in.
String isoWeek(DateTime now) {
  final wib = now.toUtc().add(const Duration(hours: 7));
  final day = DateTime.utc(wib.year, wib.month, wib.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  final n =
      thursday.difference(DateTime.utc(thursday.year, 1, 1)).inDays ~/ 7 + 1;
  return '${thursday.year}-W${n.toString().padLeft(2, '0')}';
}
