import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum LearningStatus { hidden, loading, ready, offline, empty, error }

class LearningState {
  final LearningStatus status;
  final LearningReport? report;

  /// The current week's report, which Beranda shows whatever week Tumbuh is on.
  final LearningReport? current;

  /// The week asked for; null is the current one.
  final String? week;
  final DateTime? savedAt;
  final bool? weeklySummary;

  /// Bumped each time saving the summary switch fails.
  final int saveFailures;

  const LearningState({
    this.status = LearningStatus.hidden,
    this.report,
    this.current,
    this.week,
    this.savedAt,
    this.weeklySummary,
    this.saveFailures = 0,
  });

  String get childName => (report ?? current)?.childName ?? '';

  LearningState copyWith({
    LearningStatus? status,
    LearningReport? report,
    LearningReport? current,
    String? Function()? week,
    DateTime? Function()? savedAt,
    bool? weeklySummary,
    int? saveFailures,
  }) => LearningState(
    status: status ?? this.status,
    report: report ?? this.report,
    current: current ?? this.current,
    week: week == null ? this.week : week(),
    savedAt: savedAt == null ? this.savedAt : savedAt(),
    weeklySummary: weeklySummary ?? this.weeklySummary,
    saveFailures: saveFailures ?? this.saveFailures,
  );
}

class LearningReportCubit extends Cubit<LearningState> {
  final ReportRepository repository;
  final bool Function() enabled;
  final Listenable? _trigger;
  int _request = 0;

  LearningReportCubit({
    required this.repository,
    required this.enabled,
    Listenable? trigger,
  }) : _trigger = trigger,
       super(const LearningState()) {
    _trigger?.addListener(_onTrigger);
    _onTrigger();
  }

  bool _wasEnabled = false;

  void _onTrigger() {
    if (isClosed) return;
    final on = enabled();
    if (!on) {
      _request++;
      emit(const LearningState());
    } else if (!_wasEnabled) {
      load();
    }
    _wasEnabled = on;
  }

  Future<void> load() async {
    if (isClosed || !enabled()) return;
    final request = ++_request;
    final week = state.week;
    if (state.report == null) {
      emit(state.copyWith(status: LearningStatus.loading));
    }
    try {
      final result = await repository.loadWeekly(week);
      if (isClosed || request != _request) return;
      final report = result.report;
      emit(
        state.copyWith(
          status: result.offline
              ? LearningStatus.offline
              : report.isEmpty
              ? LearningStatus.empty
              : LearningStatus.ready,
          report: report,
          current: report.isCurrent ? report : null,
          savedAt: () => result.savedAt,
        ),
      );
      if (state.weeklySummary == null && !result.offline) await _loadSummary();
    } catch (e) {
      AppLogger.warning('Report not loaded', name: 'Report', error: e);
      if (isClosed || request != _request) return;
      emit(
        LearningState(
          status: LearningStatus.error,
          week: week,
          current: state.current,
          weeklySummary: state.weeklySummary,
        ),
      );
    }
  }

  Future<void> _loadSummary() async {
    try {
      final on = await repository.api.weeklySummary();
      if (!isClosed) emit(state.copyWith(weeklySummary: on));
    } catch (e) {
      AppLogger.warning('Preferences not loaded', name: 'Report', error: e);
    }
  }

  Future<void> showWeek(String? week) {
    emit(state.copyWith(week: () => week));
    return load();
  }

  Future<void> previousWeek() async {
    final prev = state.report?.prevWeek;
    if (prev != null) await showWeek(prev);
  }

  Future<void> nextWeek() async {
    final report = state.report;
    if (report == null || report.isCurrent) return;
    await showWeek(report.nextWeek);
  }

  /// Returns false, and puts the switch back, when it could not be saved.
  Future<bool> setWeeklySummary(bool on) async {
    final before = state.weeklySummary;
    emit(state.copyWith(weeklySummary: on));
    try {
      await repository.api.setWeeklySummary(on);
      return true;
    } catch (e) {
      AppLogger.warning('Preferences not saved', name: 'Report', error: e);
      if (!isClosed) {
        emit(
          state.copyWith(
            weeklySummary: before ?? !on,
            saveFailures: state.saveFailures + 1,
          ),
        );
      }
      return false;
    }
  }

  @override
  Future<void> close() {
    _trigger?.removeListener(_onTrigger);
    return super.close();
  }
}
