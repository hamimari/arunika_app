import 'dart:typed_data';

import 'package:arunika_app/core/utils/uuid.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum MonthlyStep { cam, res }

class MonthlyState extends Equatable {
  final MonthlyStep step;
  final double overlay;
  final String sticker; // angka | bulan | polos | teks
  final MomentMedia? previous;
  final Uint8List? shot;
  final bool saving;
  final Moment? saved;
  final String? error;

  const MonthlyState({
    this.step = MonthlyStep.cam,
    this.overlay = 0.4,
    this.sticker = 'angka',
    this.previous,
    this.shot,
    this.saving = false,
    this.saved,
    this.error,
  });

  MonthlyState copyWith({
    MonthlyStep? step,
    double? overlay,
    String? sticker,
    Uint8List? shot,
    bool? saving,
    Moment? saved,
    String? error,
    bool clearShot = false,
  }) => MonthlyState(
    step: step ?? this.step,
    overlay: overlay ?? this.overlay,
    sticker: sticker ?? this.sticker,
    previous: previous,
    shot: clearShot ? null : (shot ?? this.shot),
    saving: saving ?? this.saving,
    saved: saved ?? this.saved,
    error: error,
  );

  @override
  List<Object?> get props => [step, overlay, sticker, previous?.momentId, shot?.length, saving, saved?.id, error];
}

class MonthlyPhotoCubit extends Cubit<MonthlyState> {
  final int monthN;
  final MomenChild child;
  final MomenRepository repo;
  final MomenMediaStore store;
  final MomenKeyring keyring;
  final MomenEventQueue events;
  final DateTime Function() _now;

  MonthlyPhotoCubit({
    required this.monthN,
    required this.child,
    required this.repo,
    required this.store,
    required this.keyring,
    required this.events,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const MonthlyState());

  Future<void> init() async {
    final covers = await repo.monthlyCovers(child.id);
    emit(MonthlyState(previous: covers[monthN - 1]));
  }

  void setOverlay(double v) => emit(state.copyWith(overlay: v));
  void setSticker(String s) => emit(state.copyWith(sticker: s));

  void shoot(Uint8List bytes) => emit(state.copyWith(step: MonthlyStep.res, shot: bytes));
  void retake() => emit(state.copyWith(step: MonthlyStep.cam, clearShot: true));

  /// Saves the moment (tag `bulanan`, source `monthly`) and returns it.
  Future<Moment?> save({String note = ''}) async {
    final bytes = state.shot;
    if (bytes == null || state.saving) return null;
    emit(state.copyWith(saving: true));
    try {
      final id = uuidV4();
      final imp = await store.importPhoto(bytes, child.id, id, 0);
      final today = MomenAge.day(_now());
      final own = await keyring.authorLabel() ?? AuthorLabel.bunda;
      final body = MomentBody(
        title: 'Foto bulan ke-$monthN',
        note: note.trim(),
        tag: MomentTag.bulanan,
        source: 'monthly',
        momentDate: today,
        monthN: monthN,
        sticker: state.sticker,
        authorLabel: own,
        createdAt: _now(),
        media: [imp.media.toInfo()],
      );
      for (final f in MomentBody.editable) {
        body.fieldUpdatedAt[f] = _now().toUtc().toIso8601String();
      }
      final moment = Moment(
        id: id,
        childId: child.id,
        tag: MomentTag.bulanan,
        source: 'monthly',
        momentDate: today,
        body: body,
        updatedAt: _now(),
      );
      await repo.save(moment, [imp.media]);
      await events.add('monthly_photo', {'on_time': MomenAge.monthDayWindow(child.birth, today) == monthN});
      emit(state.copyWith(saving: false, saved: moment));
      return moment;
    } catch (_) {
      emit(state.copyWith(saving: false, error: 'Belum bisa menyimpan foto. Coba lagi.'));
      return null;
    }
  }
}
