import 'dart:io';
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

/// Values the editor starts with when it is opened from somewhere else
/// (quick-save after a measurement, the monthly photo flow, an idea).
class EditorPrefill {
  final MomentTag tag;
  final String source;
  final String? title;
  final DateTime? date;
  final String? measurementId;
  final int? monthN;
  final String? sticker;
  final String? milestoneLabel;
  final List<MomentMedia> media;
  final bool fromGallery;

  const EditorPrefill({
    this.tag = MomentTag.bebas,
    this.source = 'manual',
    this.title,
    this.date,
    this.measurementId,
    this.monthN,
    this.sticker,
    this.milestoneLabel,
    this.media = const [],
    this.fromGallery = false,
  });
}

class EditorState extends Equatable {
  final MomentTag tag;
  final String title;
  final String note;
  final DateTime date;
  final bool dateFromPhoto;
  final List<MomentMedia> photos;
  final MomentMedia? video;
  final MomentMedia? voice;
  final String? milestoneLabel;
  final String? eventKey;
  final String? eventName;
  final String food;
  final Reaction? reaction;
  final bool locked;
  final bool visibleToChild;
  final Map<String, String> errors;
  final bool saving;
  final bool saved;
  final String? message;
  final bool showDriveNudge;
  final bool editing;
  final int rev;

  const EditorState({
    required this.tag,
    this.title = '',
    this.note = '',
    required this.date,
    this.dateFromPhoto = false,
    this.photos = const [],
    this.video,
    this.voice,
    this.milestoneLabel,
    this.eventKey,
    this.eventName,
    this.food = '',
    this.reaction,
    this.locked = false,
    this.visibleToChild = true,
    this.errors = const {},
    this.saving = false,
    this.saved = false,
    this.message,
    this.showDriveNudge = false,
    this.editing = false,
    this.rev = 0,
  });

  int get mediaCount => photos.length + (video == null ? 0 : 1);

  EditorState copyWith({
    MomentTag? tag,
    String? title,
    String? note,
    DateTime? date,
    bool? dateFromPhoto,
    List<MomentMedia>? photos,
    MomentMedia? video,
    bool clearVideo = false,
    MomentMedia? voice,
    bool clearVoice = false,
    String? milestoneLabel,
    bool clearMilestone = false,
    String? eventKey,
    String? eventName,
    bool clearEvent = false,
    String? food,
    Reaction? reaction,
    bool clearReaction = false,
    bool? locked,
    bool? visibleToChild,
    Map<String, String>? errors,
    bool? saving,
    bool? saved,
    String? message,
    bool clearMessage = false,
    bool? showDriveNudge,
  }) => EditorState(
    tag: tag ?? this.tag,
    title: title ?? this.title,
    note: note ?? this.note,
    date: date ?? this.date,
    dateFromPhoto: dateFromPhoto ?? this.dateFromPhoto,
    photos: photos ?? this.photos,
    video: clearVideo ? null : (video ?? this.video),
    voice: clearVoice ? null : (voice ?? this.voice),
    milestoneLabel: clearMilestone ? null : (milestoneLabel ?? this.milestoneLabel),
    eventKey: clearEvent ? null : (eventKey ?? this.eventKey),
    eventName: clearEvent ? null : (eventName ?? this.eventName),
    food: food ?? this.food,
    reaction: clearReaction ? null : (reaction ?? this.reaction),
    locked: locked ?? this.locked,
    visibleToChild: visibleToChild ?? this.visibleToChild,
    errors: errors ?? this.errors,
    saving: saving ?? this.saving,
    saved: saved ?? this.saved,
    message: clearMessage ? null : (message ?? this.message),
    showDriveNudge: showDriveNudge ?? this.showDriveNudge,
    editing: editing,
    rev: rev + 1,
  );

  @override
  List<Object?> get props => [
    tag, title, note, date, photos.map((p) => p.n).toList(), video?.n, voice?.n,
    milestoneLabel, eventKey, eventName, food, reaction, locked, visibleToChild,
    errors, saving, saved, message, showDriveNudge, rev,
  ];
}

class MomentEditorCubit extends Cubit<EditorState> {
  static const maxPhotos = 5;
  static const maxTitle = 80;
  static const maxNote = 1000;
  static const voiceN = 9;

  final MomenRepository repo;
  final MomenMediaStore mediaStore;
  final MomenKeyring keyring;
  final MomenEventQueue events;
  final MomenChild child;
  final bool Function() driveConnected;
  final DateTime Function() _now;
  final String Function() _newId;

  /// Set when editing.
  final Moment? existing;
  final EditorPrefill? prefill;
  final List<MomentMedia> _removed = [];
  bool _fromGallery = false;
  bool _dateTouched = false;
  late final String momentId;

  MomentEditorCubit({
    required this.repo,
    required this.mediaStore,
    required this.keyring,
    required this.events,
    required this.child,
    required this.driveConnected,
    this.existing,
    this.prefill,
    DateTime Function()? now,
    String Function()? newId,
  }) : _now = now ?? DateTime.now,
       _newId = newId ?? uuidV4,
       super(EditorState(tag: prefill?.tag ?? MomentTag.bebas, date: MomenAge.day((now ?? DateTime.now)()))) {
    momentId = existing?.id ?? _newId();
    _fromGallery = prefill?.fromGallery ?? false;
  }

  DateTime get today => MomenAge.day(_now());

  /// Fills the state from the moment being edited or the prefill.
  Future<void> init() async {
    final m = existing;
    if (m != null && m.body != null) {
      final b = m.body!;
      final media = await repo.media(m.id);
      emit(EditorState(
        tag: b.tag,
        title: b.title,
        note: b.note,
        date: b.momentDate,
        photos: media.where((x) => x.kind == 'photo').toList(),
        video: media.where((x) => x.kind == 'video').firstOrNull,
        voice: media.where((x) => x.kind == 'voice').firstOrNull,
        milestoneLabel: b.milestoneLabel,
        eventKey: b.eventKey,
        eventName: b.eventName,
        food: b.food ?? '',
        reaction: b.reaction,
        locked: b.locked,
        visibleToChild: b.visibleToChild,
        editing: true,
      ));
      return;
    }
    final p = prefill;
    emit(EditorState(
      tag: p?.tag ?? MomentTag.bebas,
      title: p?.title ?? '',
      date: p?.date ?? today,
      dateFromPhoto: false,
      milestoneLabel: p?.milestoneLabel,
      photos: [for (final x in p?.media ?? const <MomentMedia>[]) if (x.kind == 'photo') x],
    ));
    _dateTouched = p?.date != null;
  }

  void setTag(MomentTag t) => emit(state.copyWith(tag: t, errors: const {}));
  void setTitle(String v) => emit(state.copyWith(title: v));
  void setNote(String v) => emit(state.copyWith(note: v));
  void setFood(String v) => emit(state.copyWith(food: v));
  void setReaction(Reaction? r) => emit(r == null ? state.copyWith(clearReaction: true) : state.copyWith(reaction: r));
  void setLocked(bool v) => emit(state.copyWith(locked: v));
  void setVisible(bool v) => emit(state.copyWith(visibleToChild: v));
  void setMilestone(String? label) =>
      emit(label == null ? state.copyWith(clearMilestone: true) : state.copyWith(milestoneLabel: label));

  void setEvent({String? key, String? name}) => emit(
    key == null && name == null
        ? state.copyWith(clearEvent: true)
        : state.copyWith(eventKey: key ?? '', eventName: name),
  );

  void setDate(DateTime d) {
    _dateTouched = true;
    emit(state.copyWith(date: MomenAge.day(d), dateFromPhoto: false, errors: {...state.errors}..remove('date')));
  }

  int _nextN() {
    final used = {...state.photos.map((p) => p.n), if (state.video != null) state.video!.n};
    var n = 0;
    while (used.contains(n)) {
      n++;
    }
    return n;
  }

  /// Adds photos up to five; returns how many were added. The sixth is refused
  /// with the "Sampai 5 foto atau 1 video 30 detik." message.
  Future<int> addPhotos(List<Uint8List> files, {bool fromGallery = false, bool overLimit = false}) async {
    if (overLimit) {
      emit(state.copyWith(message: 'Sampai 5 foto atau 1 video 30 detik.'));
      return 0;
    }
    if (state.video != null) {
      emit(state.copyWith(message: 'Sampai 5 foto atau 1 video 30 detik.'));
      return 0;
    }
    var added = 0;
    for (final bytes in files) {
      if (state.photos.length >= maxPhotos) {
        emit(state.copyWith(message: 'Sampai 5 foto atau 1 video 30 detik.'));
        break;
      }
      try {
        final imp = await mediaStore.importPhoto(bytes, child.id, momentId, _nextN());
        final first = state.photos.isEmpty;
        var date = state.date;
        var fromPhoto = state.dateFromPhoto;
        if (first && !_dateTouched && !state.editing && imp.capturedAt != null) {
          final d = MomenAge.day(imp.capturedAt!);
          if (!d.isBefore(child.birth) && !d.isAfter(today)) {
            date = d;
            fromPhoto = true;
          }
        }
        emit(state.copyWith(photos: [...state.photos, imp.media], date: date, dateFromPhoto: fromPhoto, clearMessage: true));
        added++;
      } on MomenMediaException {
        emit(state.copyWith(message: 'Foto ini tidak bisa dibaca.'));
      }
    }
    if (fromGallery) _fromGallery = true;
    return added;
  }

  Future<bool> addVideo(File file) async {
    if (state.photos.isNotEmpty || state.video != null) {
      emit(state.copyWith(message: 'Sampai 5 foto atau 1 video 30 detik.'));
      return false;
    }
    try {
      final v = await mediaStore.importVideo(file, child.id, momentId, 0);
      emit(state.copyWith(video: v, clearMessage: true));
      return true;
    } on MomenMediaException catch (e) {
      emit(state.copyWith(message: e.code == 'video_too_big' ? 'Video terlalu besar' : 'Video maksimal 30 detik'));
      return false;
    }
  }

  void removePhoto(int n) {
    final gone = state.photos.where((p) => p.n == n).toList();
    _removed.addAll(gone);
    emit(state.copyWith(photos: [for (final p in state.photos) if (p.n != n) p]));
  }

  void removeVideo() {
    if (state.video != null) _removed.add(state.video!);
    emit(state.copyWith(clearVideo: true));
  }

  /// Makes photo [n] the cover (first).
  void makeCover(int n) {
    final list = [...state.photos];
    final i = list.indexWhere((p) => p.n == n);
    if (i <= 0) return;
    list.insert(0, list.removeAt(i));
    emit(state.copyWith(photos: list));
  }

  Future<void> setVoice(File recorded, int durationMs) async {
    if (state.voice != null) _removed.add(state.voice!);
    final v = await mediaStore.importVoice(recorded, child.id, momentId, voiceN, durationMs);
    emit(state.copyWith(voice: v));
  }

  void removeVoice() {
    if (state.voice != null) _removed.add(state.voice!);
    emit(state.copyWith(clearVoice: true));
  }

  Map<String, String> validate() {
    final e = <String, String>{};
    final title = state.title.trim();
    if (title.isEmpty) e['title'] = 'Judul wajib diisi';
    if (title.length > maxTitle) e['title'] = 'Judul maksimal $maxTitle huruf';
    if (state.note.length > maxNote) e['note'] = 'Cerita maksimal 1.000 huruf';
    if (state.date.isBefore(child.birth)) e['date'] = 'Tanggal tidak boleh sebelum ${child.name} lahir';
    if (state.date.isAfter(today)) e['date'] = 'Tanggal tidak boleh di masa depan';
    if (state.tag == MomentTag.tradisi && (state.eventKey ?? '').isEmpty && (state.eventName ?? '').trim().isEmpty) {
      e['event'] = 'Pilih acara';
    }
    return e;
  }

  Future<void> save() async {
    final errors = validate();
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors));
      return;
    }
    emit(state.copyWith(saving: true, errors: const {}));
    final own = await keyring.authorLabel() ?? AuthorLabel.bunda;
    final s = state;
    final now = _now();
    final media = <MomentMedia>[...s.photos, ?s.video, ?s.voice];
    final infos = [for (final m in media) m.toInfo()];
    MomentBody body;
    final old = existing?.body;
    if (old == null) {
      body = MomentBody(
        title: s.title.trim(),
        note: s.note.trim(),
        tag: s.tag,
        source: _source(s),
        momentDate: s.date,
        milestoneLabel: s.tag == MomentTag.milestone ? s.milestoneLabel : null,
        eventKey: s.tag == MomentTag.tradisi ? s.eventKey : null,
        eventName: s.tag == MomentTag.tradisi ? s.eventName : null,
        food: s.tag == MomentTag.mpasi ? s.food.trim() : null,
        reaction: s.tag == MomentTag.mpasi ? s.reaction : null,
        measurementId: prefill?.measurementId,
        sticker: prefill?.sticker,
        monthN: prefill?.monthN,
        locked: s.locked,
        visibleToChild: s.visibleToChild,
        authorLabel: own,
        createdAt: now,
        media: infos,
      );
      for (final f in MomentBody.editable) {
        body.fieldUpdatedAt[f] = now.toUtc().toIso8601String();
      }
    } else {
      body = old.copy();
      void set(String f, Object? v) {
        if (body.field(f) != v) body.setField(f, v, at: now);
      }
      set('title', s.title.trim());
      set('note', s.note.trim());
      set('moment_date', s.date);
      set('locked', s.locked);
      set('visible_to_child', s.visibleToChild);
      set('milestone_label', s.tag == MomentTag.milestone ? s.milestoneLabel : null);
      set('event_key', s.tag == MomentTag.tradisi ? s.eventKey : null);
      set('event_name', s.tag == MomentTag.tradisi ? s.eventName : null);
      set('food', s.tag == MomentTag.mpasi ? s.food.trim() : null);
      set('reaction', s.tag == MomentTag.mpasi ? s.reaction : null);
      body.tag = s.tag;
      body.media = infos;
      if (own != body.authorLabel) body.editedByLabel = own;
    }
    final moment = Moment(
      id: momentId,
      childId: child.id,
      tag: body.tag,
      source: body.source,
      momentDate: body.momentDate,
      body: body,
      version: existing?.version ?? 0,
      updatedAt: now,
    );
    await repo.save(moment, media);
    for (final m in _removed) {
      for (final p in [m.localPath, m.thumbPath]) {
        if (p != null) {
          try { File(p).deleteSync(); } catch (_) {}
        }
      }
    }
    if (existing == null) await events.add('moment_created', {'src': body.source});
    var nudge = false;
    if (existing == null && !driveConnected() && await repo.totalCount(child.id) == 10 && await repo.kv('drive_nudge_shown') == null) {
      await repo.setKv('drive_nudge_shown', '1');
      nudge = true;
    }
    emit(state.copyWith(saving: false, saved: true, showDriveNudge: nudge));
  }

  String _source(EditorState s) {
    if (prefill != null && prefill!.source != 'manual') return prefill!.source;
    if (s.tag == MomentTag.tradisi) return 'tradisi';
    return _fromGallery ? 'gallery' : 'manual';
  }

  @override
  Future<void> close() async {
    if (!state.saved && !state.editing) {
      // Unsaved new moment: drop what was imported.
      await mediaStore.deleteMoment(child.id, momentId);
    }
    return super.close();
  }
}
