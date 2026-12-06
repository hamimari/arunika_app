import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum TimelineFilter { all, milestone, bulanan, tradisi, ukur }

class TimelineEntry {
  final Moment moment;
  final List<MomentMedia> media;
  const TimelineEntry(this.moment, this.media);
}

class TimelineGroup {
  final String key;
  final String title;
  final String subtitle;
  final int number;
  final List<TimelineEntry> entries;
  const TimelineGroup(this.key, this.title, this.subtitle, this.number, this.entries);
}

class TimelineState extends Equatable {
  final bool loaded;
  final MomenChild? child;
  final TimelineFilter filter;
  final List<TimelineGroup> groups;
  final bool expandedAll;
  final int totalMoments;

  /// Month number when the monthly card shows, else null.
  final int? monthlyN;
  final List<MomenIdea> ideas;
  final String ageHeading;

  /// null: Drive not connected.
  final DateTime? lastBackup;
  final bool driveConnected;
  final int rev;

  const TimelineState({
    this.loaded = false,
    this.child,
    this.filter = TimelineFilter.all,
    this.groups = const [],
    this.expandedAll = false,
    this.totalMoments = 0,
    this.monthlyN,
    this.ideas = const [],
    this.ageHeading = '',
    this.lastBackup,
    this.driveConnected = false,
    this.rev = 0,
  });

  String get childName => child?.name ?? '';
  bool get isEmpty => totalMoments == 0;

  static const visibleGroups = 2;

  List<TimelineGroup> get shownGroups =>
      expandedAll ? groups : groups.take(visibleGroups).toList();

  List<TimelineGroup> get hiddenGroups =>
      expandedAll ? const [] : groups.skip(visibleGroups).toList();

  int get hiddenMoments => hiddenGroups.fold(0, (s, g) => s + g.entries.length);

  /// The oldest hidden group's number for "Lihat bulan ke-{n} sampai lahir".
  int get hiddenFromNumber => hiddenGroups.isEmpty ? 0 : hiddenGroups.first.number;

  TimelineState copyWith({TimelineFilter? filter, bool? expandedAll}) => TimelineState(
    loaded: loaded,
    child: child,
    filter: filter ?? this.filter,
    groups: groups,
    expandedAll: expandedAll ?? this.expandedAll,
    totalMoments: totalMoments,
    monthlyN: monthlyN,
    ideas: ideas,
    ageHeading: ageHeading,
    lastBackup: lastBackup,
    driveConnected: driveConnected,
    rev: rev + 1,
  );

  @override
  List<Object?> get props => [loaded, child?.id, filter, expandedAll, totalMoments, monthlyN, rev];
}

class MomentTimelineCubit extends Cubit<TimelineState> {
  final MomenRepository repo;
  final MomenContentRepository content;
  final MomenSyncController sync;
  final DriveBackup? drive;
  final bool Function() enabled;
  final Future<MomenChild?> Function() _child;
  final DateTime Function() _now;

  StreamSubscription<void>? _sub;
  TimelineFilter _filter = TimelineFilter.all;
  bool _expanded = false;

  MomentTimelineCubit({
    required this.repo,
    required this.content,
    required this.sync,
    required this.enabled,
    this.drive,
    Future<MomenChild?> Function()? child,
    DateTime Function()? now,
  }) : _child = child ?? MomenChild.first,
       _now = now ?? DateTime.now,
       super(const TimelineState()) {
    _sub = repo.changes.listen((_) => load());
    sync.addListener(_onSync);
  }

  SyncStatus? _lastStatus;
  void _onSync() {
    if (_lastStatus != sync.status && sync.status == SyncStatus.idle) load();
    _lastStatus = sync.status;
  }

  Future<void> load() async {
    if (!enabled() || isClosed) return;
    try {
      final child = await _child();
      if (child == null) {
        if (!isClosed) emit(const TimelineState(loaded: true));
        return;
      }
      final c = await content.load();
      final moments = await repo.moments(child.id);
      final byMoment = await repo.mediaFor(moments.map((m) => m.id));
      final groups = buildGroups(child.birth, moments, byMoment, _filter);
      final today = _now();
      final n = MomenAge.monthDayWindow(child.birth, today);
      final months = MomenAge.of(child.birth, today).months;
      final hasMonthly = n == null ? true : await repo.hasMonthlyPhoto(child.id, n);
      DateTime? last;
      var connected = false;
      if (drive != null) {
        connected = await drive!.auth.isConnected();
        if (connected) last = await drive!.lastBackupAt();
      }
      if (isClosed) return;
      emit(
        TimelineState(
          loaded: true,
          child: child,
          filter: _filter,
          groups: groups,
          expandedAll: _expanded,
          totalMoments: moments.length,
          monthlyN: hasMonthly ? null : n,
          ideas: c.ideasFor(months),
          ageHeading: MomenAge.of(child.birth, today).cardLabel,
          lastBackup: last,
          driveConnected: connected,
          rev: state.rev + 1,
        ),
      );
    } catch (e, st) {
      AppLogger.error('Momen timeline load failed', name: 'Momen', error: e, stackTrace: st);
    }
  }

  void setFilter(TimelineFilter f) {
    _filter = f;
    load();
  }

  void expandAll() {
    _expanded = true;
    load();
  }

  Future<void> refresh() async {
    await sync.run();
    await load();
  }

  /// Groups newest first, filtered; empty groups are dropped.
  static List<TimelineGroup> buildGroups(
    DateTime birth,
    List<Moment> moments,
    Map<String, List<MomentMedia>> media,
    TimelineFilter filter,
  ) {
    bool keep(Moment m) => switch (filter) {
      TimelineFilter.all => true,
      TimelineFilter.milestone => m.tag == MomentTag.milestone,
      TimelineFilter.bulanan => m.tag == MomentTag.bulanan,
      TimelineFilter.tradisi => m.tag == MomentTag.tradisi,
      TimelineFilter.ukur => m.tag == MomentTag.ukur,
    };
    final byKey = <String, List<TimelineEntry>>{};
    final order = <String>[];
    for (final m in moments) {
      if (!keep(m)) continue;
      final k = MomenAge.of(birth, m.momentDate).groupKey;
      if (!byKey.containsKey(k)) order.add(k);
      byKey.putIfAbsent(k, () => []).add(TimelineEntry(m, media[m.id] ?? const []));
    }
    return [
      for (final k in order)
        TimelineGroup(
          k,
          MomenAge.groupTitle(k),
          '${MomenAge.groupRange(birth, k)} · ${byKey[k]!.length} momen',
          int.parse(k.substring(1)),
          byKey[k]!,
        ),
    ];
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    sync.removeListener(_onSync);
    return super.close();
  }
}
