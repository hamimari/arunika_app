import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/services/nature/nature_errors.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum JournalStatus { loading, loaded, empty, error }

class JournalState extends Equatable {
  final JournalStatus status;
  final NatureJournal journal;

  /// Which group the child is filtering by; empty means all of them.
  final String groupFilter;
  final NatureBlock? block;

  const JournalState({
    this.status = JournalStatus.loading,
    this.journal = const NatureJournal(),
    this.groupFilter = '',
    this.block,
  });

  /// The entries on screen, newest find first.
  List<NatureJournalEntry> get visible {
    final entries = groupFilter.isEmpty
        ? journal.entries
        : journal.entries.where((e) => e.group == groupFilter).toList();
    final sorted = [...entries]
      ..sort((a, b) => b.lastFoundAt.compareTo(a.lastFoundAt));
    return sorted;
  }

  /// The groups the child has actually found, for the filter row.
  List<String> get groups {
    final found = journal.entries.map((e) => e.group).toSet().toList()..sort();
    return found;
  }

  int get pendingCount => journal.entries.where((e) => e.pendingSync).length;

  JournalState copyWith({
    JournalStatus? status,
    NatureJournal? journal,
    String? groupFilter,
    NatureBlock? block,
  }) => JournalState(
    status: status ?? this.status,
    journal: journal ?? this.journal,
    groupFilter: groupFilter ?? this.groupFilter,
    block: block,
  );

  @override
  List<Object?> get props => [status, journal, groupFilter, block];
}

/// The Jurnal Alam screen.
///
/// It opens with whatever the device has, so a child in a park with no signal
/// still sees their finds, and it pushes anything waiting as soon as it can.
class NatureJournalCubit extends Cubit<JournalState> {
  final NatureRepository repository;
  final String childId;

  NatureJournalCubit({required this.repository, required this.childId})
    : super(const JournalState());

  Future<void> load() async {
    emit(state.copyWith(status: JournalStatus.loading));
    try {
      final journal = await repository.journal(childId);
      emit(
        state.copyWith(
          status: journal.entries.isEmpty
              ? JournalStatus.empty
              : JournalStatus.loaded,
          journal: journal,
        ),
      );
    } on NatureException catch (error) {
      emit(state.copyWith(status: JournalStatus.error, block: error.block));
    }
  }

  void filterByGroup(String group) => emit(
    state.copyWith(groupFilter: group == state.groupFilter ? '' : group),
  );

  /// Claims a finished mission. The sticker is the reward; nothing is bought.
  Future<void> claimMission(String missionId) async {
    try {
      final claimed = await repository.claimMission(childId, missionId);
      final missions = state.journal.missions
          .map((m) => m.id == claimed.id ? claimed : m)
          .toList();
      emit(
        state.copyWith(
          journal: NatureJournal(
            entries: state.journal.entries,
            level: state.journal.level,
            found: state.journal.found,
            nextLevelAt: state.journal.nextLevelAt,
            badges: state.journal.badges,
            missions: missions,
          ),
        ),
      );
    } on NatureException catch (error) {
      emit(state.copyWith(block: error.block));
    }
  }
}
