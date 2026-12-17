import 'dart:async';
import 'dart:convert';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class MomentMapState extends Equatable {
  final bool loaded;
  final MomenChild? child;
  final YearMap? map;
  final MomenMapTheme? theme;
  final int total;
  final int rev;

  const MomentMapState({
    this.loaded = false,
    this.child,
    this.map,
    this.theme,
    this.total = 0,
    this.rev = 0,
  });

  @override
  List<Object?> get props => [loaded, child?.id, map?.year, total, rev];
}

/// The Peta view. It reads the same moments as the timeline (PRD R9.1).
class MomentMapCubit extends Cubit<MomentMapState> {
  static String hiddenKey(String childId) => 'hidden_events_$childId';

  final MomenRepository repo;
  final MomenContentRepository content;
  final Future<List<String>> Function(String childId) hiddenEvents;
  final Future<MomenChild?> Function() _child;
  final DateTime Function() _now;

  StreamSubscription<void>? _sub;
  int? _year;

  MomentMapCubit({
    required this.repo,
    required this.content,
    required this.hiddenEvents,
    Future<MomenChild?> Function()? child,
    DateTime Function()? now,
  }) : _child = child ?? MomenChild.first,
       _now = now ?? DateTime.now,
       super(const MomentMapState()) {
    _sub = repo.changes.listen((_) => _emit());
  }

  /// Shows what is on the phone at once, then asks the server which events the
  /// family turned off.
  Future<void> load() async {
    await _emit();
    final child = state.child;
    if (child == null) return;
    try {
      await repo.setKv(
        hiddenKey(child.id),
        jsonEncode(await hiddenEvents(child.id)),
      );
    } catch (_) {
      return;
    }
    await _emit();
  }

  Future<void> selectYear(int year) {
    _year = year;
    return _emit();
  }

  Future<void> _emit() async {
    if (isClosed) return;
    try {
      final child = await _child();
      if (child == null) {
        if (!isClosed) emit(const MomentMapState(loaded: true));
        return;
      }
      final c = await content.load();
      final moments = await repo.moments(child.id);
      final media = await repo.mediaFor(moments.map((m) => m.id));
      final hidden = await repo.kv(hiddenKey(child.id));
      final map = YearMap.build(
        birth: child.birth,
        today: _now(),
        year: _year,
        moments: moments,
        letters: await repo.letters(child.id),
        media: media,
        events: c.events,
        hiddenEvents: {
          if (hidden != null) ...(jsonDecode(hidden) as List).cast<String>(),
        },
      );
      if (isClosed) return;
      emit(
        MomentMapState(
          loaded: true,
          child: child,
          map: map,
          theme: c.mapTheme(map.year),
          total: moments.length,
          rev: state.rev + 1,
        ),
      );
    } catch (e, st) {
      AppLogger.error(
        'Momen map load failed',
        name: 'Momen',
        error: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
