import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/data/models/response/angka_response.dart';
import 'package:arunika_app/data/repositories/angka_repository.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AngkaStatus {
  /// Logged out or `belajar_angka` off: nothing Angka-related shows.
  hidden,
  loading,
  loaded,

  /// Logged in but the account has no child to record progress for.
  noChild,
  error,
}

/// A level card's state. Premium wins over everything: a lapsed subscriber
/// sees the lock, and their stars return when they subscribe again.
enum AngkaLevelState {
  premiumLocked,
  prerequisiteLocked,
  notStarted,
  inProgress,
  done,
}

class AngkaState extends Equatable {
  final AngkaStatus status;
  final AngkaManifest? manifest;
  final Map<String, AngkaLevelProgress> progress;

  /// The child's name for the copy ("Disarankan untuk hamiz"); empty when
  /// unknown.
  final String childName;

  const AngkaState({
    this.status = AngkaStatus.hidden,
    this.manifest,
    this.progress = const {},
    this.childName = '',
  });

  bool get premium => manifest?.premium ?? false;
  List<AngkaManifestNumber> get numbers => manifest?.numbers ?? const [];
  List<AngkaManifestLevel> get levels => manifest?.levels ?? const [];

  AngkaLevelState levelState(AngkaManifestLevel l) {
    if (l.locked) return AngkaLevelState.premiumLocked;
    final pre = l.prerequisiteId;
    if (pre != null && !(progress[pre]?.completed ?? false)) {
      return AngkaLevelState.prerequisiteLocked;
    }
    final p = progress[l.id];
    if (p == null) return AngkaLevelState.notStarted;
    if (p.inProgress) return AngkaLevelState.inProgress;
    return p.completed ? AngkaLevelState.done : AngkaLevelState.notStarted;
  }

  List<AngkaAgeGroup> get ageGroups => manifest?.ageGroups ?? const [];
  int get startAge => manifest?.startAge ?? 3;
  int? get childAge => manifest?.childAge;

  /// The child's starting level, or null with no levels.
  AngkaManifestLevel? get startLevel {
    final id = manifest?.startLevelId;
    return levels.where((l) => l.id == id).firstOrNull ?? levels.firstOrNull;
  }

  /// "Level n": the level's place in the ladder.
  int levelNumber(String id) {
    final i = levels.indexWhere((l) => l.id == id);
    if (i < 0) return 0;
    final n = levels[i].number;
    return n > 0 ? n : i + 1;
  }

  List<AngkaManifestLevel> levelsOf(int age) => [
    for (final l in levels)
      if (l.age == age) l,
  ];

  AngkaAgeGroup? ageGroup(int age) =>
      ageGroups.where((g) => g.age == age).firstOrNull;

  /// The age group the child is working in: the group of the first level
  /// from the starting level on that isn't completed (the last one when all
  /// are).
  int get currentAge {
    final start = levels.indexWhere((l) => l.id == startLevel?.id);
    if (start < 0) return startAge;
    for (final l in levels.skip(start)) {
      if (!(progress[l.id]?.completed ?? false)) return l.age;
    }
    return levels.last.age;
  }

  /// A group is locked when none of its levels can be played yet: each is
  /// premium-locked or waits on an unfinished level.
  bool groupLocked(int age) {
    final ls = levelsOf(age);
    if (ls.isEmpty) return true;
    if (age < startAge) return false;
    return ls.every((l) {
      final pre = l.prerequisiteId;
      return pre != null && !(progress[pre]?.completed ?? false);
    });
  }

  List<int> get tracingDone => manifest?.tracingDone ?? const [];

  /// Whether [n]'s Tebalkan tab shows: it has a guide, it isn't locked, and
  /// the child is old enough (an unknown age shows it).
  bool canTrace(AngkaManifestNumber n) {
    final minAge = n.tracingMinAge;
    if (minAge == null || n.locked) return false;
    final age = manifest?.childAge;
    return age == null || age >= minAge;
  }

  /// A digit counts as traced; 10 once both 1 and 0 are.
  bool traced(int value) => value == 10
      ? tracingDone.contains(1) && tracingDone.contains(0)
      : tracingDone.contains(value);

  /// Best stars earned in an age group, out of 3 per level.
  int groupStars(int age) => [
    for (final l in levelsOf(age)) progress[l.id]?.bestStars ?? 0,
  ].fold(0, (a, b) => a + b);

  /// The most recently played level with a session in progress, still open
  /// to this account.
  AngkaManifestLevel? get continueLevel {
    AngkaManifestLevel? best;
    DateTime? bestAt;
    for (final l in levels) {
      final p = progress[l.id];
      if (p == null || !p.inProgress) continue;
      if (levelState(l) != AngkaLevelState.inProgress) continue;
      final at = p.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      if (bestAt == null || at.isAfter(bestAt)) {
        best = l;
        bestAt = at;
      }
    }
    return best;
  }

  /// The level after [id] in display order, if it is open to play.
  AngkaManifestLevel? nextOpenLevel(String id) {
    final i = levels.indexWhere((l) => l.id == id);
    if (i < 0 || i + 1 >= levels.length) return null;
    final next = levels[i + 1];
    final s = levelState(next);
    return s == AngkaLevelState.premiumLocked ||
            s == AngkaLevelState.prerequisiteLocked
        ? null
        : next;
  }

  AngkaState copyWith({
    AngkaStatus? status,
    AngkaManifest? manifest,
    Map<String, AngkaLevelProgress>? progress,
    String? childName,
  }) => AngkaState(
    status: status ?? this.status,
    manifest: manifest ?? this.manifest,
    progress: progress ?? this.progress,
    childName: childName ?? this.childName,
  );

  @override
  List<Object?> get props => [status, manifest, progress, childName];
}

/// Belajar Angka for the account's first child, shared by the Angka screens
/// and the Beranda "Lanjutkan belajar" row.
class AngkaCubit extends Cubit<AngkaState> {
  final AngkaRepository repository;
  final Future<String?> Function() _childId;
  final Future<String?> Function() _childName;
  final bool Function() _enabled;
  final Listenable? _trigger;

  String? _loadedChildId;

  /// [enabled] is "logged in and `belajar_angka` on"; [trigger] fires when
  /// either may have changed.
  AngkaCubit({
    required this.repository,
    required bool Function() enabled,
    Future<String?> Function()? childId,
    Future<String?> Function()? childName,
    Listenable? trigger,
  }) : _enabled = enabled,
       _childId = childId ?? GrowthCubit.firstChildId,
       _childName = childName ?? firstChildName,
       _trigger = trigger,
       super(const AngkaState()) {
    _trigger?.addListener(_onTrigger);
    _onTrigger();
  }

  void _onTrigger() {
    if (isClosed) return;
    if (!_enabled()) {
      _loadedChildId = null;
      repository.clear();
      emit(const AngkaState());
    } else if (state.status == AngkaStatus.hidden) {
      load();
    }
  }

  String? get childId => _loadedChildId;

  /// The cached profile's first child's name, or null.
  static Future<String?> firstChildName() async {
    try {
      final p = await LocalProfileStorage.get();
      return p == null || p.children.isEmpty ? null : p.children.first.name;
    } catch (_) {
      return null;
    }
  }

  /// Loads the manifest and the child's progress, first retrying any level
  /// whose complete failed. [force] skips the manifest's 15-minute window
  /// (pull-to-refresh, back from the paywall or a level).
  Future<void> load({bool force = false}) async {
    if (!_enabled()) return;
    if (state.manifest == null) {
      emit(state.copyWith(status: AngkaStatus.loading));
    }
    try {
      final childId = await _childId();
      if (childId == null) {
        if (!isClosed) emit(const AngkaState(status: AngkaStatus.noChild));
        return;
      }
      await repository.retryPendingCompletes(childId);
      final results = await Future.wait([
        repository.manifest(force: force, childId: childId),
        repository.progress(childId),
      ]);
      if (isClosed) return;
      _loadedChildId = childId;
      final name = await _childName();
      if (isClosed) return;
      emit(
        AngkaState(
          status: AngkaStatus.loaded,
          childName: name ?? '',
          manifest: results[0] as AngkaManifest,
          progress: {
            for (final p in results[1] as List<AngkaLevelProgress>)
              p.levelId: p,
          },
        ),
      );
    } catch (e) {
      AppLogger.warning('Failed to load Angka', name: 'Angka', error: e);
      if (!isClosed) {
        emit(
          state.copyWith(
            status: state.manifest == null
                ? AngkaStatus.error
                : AngkaStatus.loaded,
          ),
        );
      }
    }
  }

  /// Records a traced digit and updates the "rapi" marks. Never throws: a
  /// lost record only costs the mark.
  Future<void> completeTracing(int digit) async {
    final id = childId;
    final m = state.manifest;
    if (id == null || m == null) return;
    try {
      final done = await repository.completeTracing(id, digit);
      if (!isClosed) emit(state.copyWith(manifest: m.withTracingDone(done)));
    } catch (e) {
      AppLogger.warning('Tracing not saved', name: 'Angka', error: e);
    }
  }

  /// Laporan Angka for the loaded child.
  Future<AngkaReport> report() => repository.report(childId ?? '');

  /// A Kenal Angka card. Throws [AngkaLockedException] or [AngkaException].
  Future<AngkaNumberCard> number(int value) async {
    try {
      return await repository.number(value);
    } on AngkaLockedException {
      await load(force: true);
      rethrow;
    }
  }

  @override
  Future<void> close() {
    _trigger?.removeListener(_onTrigger);
    return super.close();
  }
}
