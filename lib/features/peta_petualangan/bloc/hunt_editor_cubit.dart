import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hunt_repository.dart';
import '../data/map_store.dart';
import '../data/map_sync.dart';
import '../data/pack_cache.dart';
import '../data/pp_api.dart';
import '../data/pp_family.dart';
import '../data/pp_ids.dart';
import '../data/pp_media_io.dart';
import '../data/pp_models.dart';
import '../domain/clue_filter.dart';
import '../domain/component.dart';
import '../domain/hunt_validator.dart';
import '../domain/idea_apply.dart';
import '../domain/map_doc.dart';
import '../ui/pp_strings.dart';

class HuntEditorState {
  final bool loading;
  final bool missing;
  final MapDoc? doc;
  final PpPack? pack;
  final PpFamily family;
  final Hunt? hunt;
  final String layerId;

  /// Index into the clues of the pin being edited.
  final int? selected;

  /// Index of a pin waiting to be moved to the next tapped cell.
  final int? moving;
  final List<PpRiddle> riddles;
  final List<PpIdea> ideas;

  /// Why the last tap or action was refused.
  final String? message;

  /// What stops the hunt from being ready.
  final List<HuntProblem> problems;
  final bool offline;
  final bool busy;
  final bool recording;
  final int recordSeconds;

  /// The child hides the treasure: no recording, checklist needs the gate.
  final bool roleSwap;
  final bool checklistLocked;

  /// The free limit was reached; the page offers Premium behind the gate.
  final bool premiumNeeded;

  /// The server copy when another phone changed the hunt.
  final Hunt? conflict;

  /// The hunt was just made ready.
  final bool done;

  const HuntEditorState({
    this.loading = true,
    this.missing = false,
    this.doc,
    this.pack,
    this.family = const PpFamily(),
    this.hunt,
    this.layerId = 'luar',
    this.selected,
    this.moving,
    this.riddles = const [],
    this.ideas = const [],
    this.message,
    this.problems = const [],
    this.offline = false,
    this.busy = false,
    this.recording = false,
    this.recordSeconds = 0,
    this.roleSwap = false,
    this.checklistLocked = false,
    this.premiumNeeded = false,
    this.conflict,
    this.done = false,
  });

  List<Clue> get clues => hunt?.clues ?? const [];

  Clue? get selectedClue => selected == null || selected! >= clues.length
      ? null
      : clues[selected!];

  bool get canMakeReady =>
      !busy && hunt != null && hunt!.checklist.complete && !checklistLocked;

  /// "DALAM · KAMAR HAMIZ", "LUAR · HALAMAN".
  String placeOf(Clue clue) {
    final side = clue.layer == 'dalam' ? 'DALAM' : 'LUAR';
    var room = clue.layer == 'dalam' ? 'Rumah' : 'Halaman';
    for (final r in doc?.layer(clue.layer)?.rooms ?? const <MapRoom>[]) {
      if (r.contains(clue.x, clue.y)) {
        room = r.name;
        break;
      }
    }
    return '$side · ${room.toUpperCase()}';
  }

  /// The safe item a pin belongs to, whose riddles are offered.
  ComponentMeta? anchorOf(Clue clue) {
    final layer = doc?.layer(clue.layer);
    if (layer == null || pack == null) return null;
    final item = HuntValidator.anchorFor(
      layer,
      pack!.components,
      clue.x,
      clue.y,
    );
    return item == null ? null : pack!.components[item.c];
  }

  HuntEditorState copyWith({
    bool? loading,
    bool? missing,
    MapDoc? doc,
    PpPack? pack,
    PpFamily? family,
    Hunt? hunt,
    String? layerId,
    int? Function()? selected,
    int? Function()? moving,
    List<PpRiddle>? riddles,
    List<PpIdea>? ideas,
    String? Function()? message,
    List<HuntProblem>? problems,
    bool? offline,
    bool? busy,
    bool? recording,
    int? recordSeconds,
    bool? roleSwap,
    bool? checklistLocked,
    bool? premiumNeeded,
    Hunt? Function()? conflict,
    bool? done,
  }) => HuntEditorState(
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    doc: doc ?? this.doc,
    pack: pack ?? this.pack,
    family: family ?? this.family,
    hunt: hunt ?? this.hunt,
    layerId: layerId ?? this.layerId,
    selected: selected != null ? selected() : this.selected,
    moving: moving != null ? moving() : this.moving,
    riddles: riddles ?? this.riddles,
    ideas: ideas ?? this.ideas,
    message: message != null ? message() : this.message,
    problems: problems ?? this.problems,
    offline: offline ?? this.offline,
    busy: busy ?? this.busy,
    recording: recording ?? this.recording,
    recordSeconds: recordSeconds ?? this.recordSeconds,
    roleSwap: roleSwap ?? this.roleSwap,
    checklistLocked: checklistLocked ?? this.checklistLocked,
    premiumNeeded: premiumNeeded ?? this.premiumNeeded,
    conflict: conflict != null ? conflict() : this.conflict,
    done: done ?? this.done,
  );
}

class HuntEditorCubit extends Cubit<HuntEditorState> {
  static const maxRecording = Duration(seconds: 30);
  static const maxText = 200;
  static const defaultTitle = 'Harta Karun di Rumah';

  final String mapId;
  final String? huntId;
  final bool roleSwap;
  final MapStore store;
  final MapSync sync;
  final HuntRepository hunts;
  final PackCache packs;
  final PpApi api;
  final PpFamilySource families;
  final ServerParentGate gate;
  final PpRecorder recorder;
  final PpAudio audio;
  final PpTts tts;
  final Future<ClueFilter> Function() filter;
  final String Function() newId;

  ClueFilter? _filter;
  Timer? _recordTimer;
  AskGate? _ask;

  HuntEditorCubit({
    required this.mapId,
    this.huntId,
    this.roleSwap = false,
    required this.store,
    required this.sync,
    required this.hunts,
    required this.packs,
    required this.api,
    required this.families,
    required this.gate,
    required this.recorder,
    required this.audio,
    required this.tts,
    Future<ClueFilter> Function()? filter,
    String Function()? newId,
  }) : filter = filter ?? ClueFilter.load,
       newId = newId ?? uuidV4,
       super(const HuntEditorState());

  /// Opens a hunt, or starts a new one. The page has passed the gate.
  Future<void> load(AskGate ask) async {
    await sync.flush();
    var map = await store.get(mapId);
    if (map == null) {
      emit(state.copyWith(loading: false, missing: true));
      return;
    }
    final family = await families.load();
    final pack = await packs.current();
    _filter = await filter();
    var offline = false;
    String? message;
    // The server needs the map before it can hold a hunt on it.
    if (await sync.syncMap(mapId) == SyncOutcome.offline) offline = true;
    map = await store.get(mapId) ?? map;

    var hunt = huntId == null ? null : (await hunts.get(huntId!))?.hunt;
    final dirty = huntId != null && (await hunts.get(huntId!))?.dirty == true;
    try {
      if (huntId != null && !dirty) {
        hunt = await hunts.fetch(huntId!);
      } else if (huntId == null) {
        hunt = await hunts.create(
          mapId: mapId,
          id: newId(),
          title: defaultTitle,
          createdBy: roleSwap ? 'child' : 'parent',
          ask: ask,
        );
      }
    } on PpApiError catch (e) {
      offline = e.offline;
      if (!e.offline) message = PpStrings.generic;
    } on GateCancelled {
      if (!isClosed) emit(state.copyWith(loading: false, missing: true));
      return;
    }
    // Kept on the phone until it can be created on the server (rev 0).
    hunt ??= Hunt(
      id: huntId ?? newId(),
      mapId: mapId,
      title: defaultTitle,
      createdBy: roleSwap ? 'child' : 'parent',
      mapRev: map.baseRev,
      rev: 0,
    );
    if (roleSwap) gate.invalidate();
    if (isClosed) return;
    emit(
      state.copyWith(
        loading: false,
        doc: map.doc,
        pack: pack,
        family: family,
        hunt: hunt,
        layerId: map.doc.layer('dalam') != null ? 'dalam' : 'luar',
        offline: offline,
        message: () => message ?? (offline ? PpStrings.huntOffline : null),
        roleSwap: roleSwap,
        checklistLocked: roleSwap,
      ),
    );
    _validate();
    if (!offline) {
      try {
        final ideas = await api.ideas();
        if (!isClosed) emit(state.copyWith(ideas: ideas));
      } on PpApiError catch (e) {
        AppLogger.warning('Ideas: ${e.code}', name: 'PpHunt');
      }
    }
  }

  void setLayer(String id) {
    if (state.doc?.layer(id) != null) emit(state.copyWith(layerId: id));
  }

  /// Why a pin may not go there (R3.7); null when it may.
  String? refusal(String layerId, int x, int y, {int? ignore}) {
    final layer = state.doc?.layer(layerId);
    final pack = state.pack?.components;
    if (layer == null || pack == null) return PpStrings.generic;
    String label(String id) => (pack[id]?.label ?? id).toLowerCase();
    final blocking = HuntValidator.blockingAt(layer, pack, x, y);
    if (blocking != null) {
      return 'Tertutup ${label(blocking)}: petunjuk tidak boleh di sini.';
    }
    final unsafe = HuntValidator.unsafeNear(layer, pack, x, y);
    if (unsafe != null) {
      return 'Dekat ${label(unsafe)}: petunjuk tidak boleh di sini.';
    }
    final room = HuntValidator.unsafeRoomAt(layer, x, y);
    if (room != null) {
      return 'Di ${room.name}: petunjuk tidak boleh di sini.';
    }
    for (final (i, c) in state.clues.indexed) {
      if (i != ignore && c.layer == layerId && c.x == x && c.y == y) {
        return 'Sudah ada titik di sini.';
      }
    }
    return null;
  }

  /// Positions 1..N in list order, the last one the treasure.
  static List<Clue> renumber(List<Clue> clues) => [
    for (final (i, c) in clues.indexed)
      c.copyWith(position: i + 1, isTreasure: i == clues.length - 1),
  ];

  Future<void> tapCell(int x, int y) async {
    if (state.hunt == null) return;
    final layerId = state.layerId;
    final moving = state.moving;
    if (moving == null) {
      final at = state.clues.indexWhere(
        (c) => c.layer == layerId && c.x == x && c.y == y,
      );
      if (at >= 0) return select(at);
    }
    final why = refusal(layerId, x, y, ignore: moving);
    if (why != null) {
      emit(state.copyWith(message: () => why));
      return;
    }
    if (moving != null) {
      final clues = [...state.clues]
        ..[moving] = state.clues[moving].copyWith(
          layer: layerId,
          x: x,
          y: y,
          needsMove: false,
        );
      emit(state.copyWith(moving: () => null, message: () => null));
      _setClues(clues);
      return select(moving);
    }
    // Riddle clues plus the treasure.
    if (state.clues.length >= state.family.maxClues + 1) {
      emit(
        state.copyWith(
          premiumNeeded: !state.family.premium,
          message: () => state.family.premium
              ? 'Petunjuknya sudah paling banyak.'
              : 'Perburuan gratis berisi maksimal 3 petunjuk.',
        ),
      );
      return;
    }
    emit(state.copyWith(message: () => null));
    _setClues([
      ...state.clues,
      Clue(id: newId(), position: 0, layer: layerId, x: x, y: y),
    ]);
    return select(state.clues.length - 1);
  }

  void premiumOffered() => emit(state.copyWith(premiumNeeded: false));

  Future<void> select(int index) async {
    if (index < 0 || index >= state.clues.length) return;
    final clue = state.clues[index];
    emit(
      state.copyWith(
        selected: () => index,
        layerId: clue.layer,
        riddles: const [],
      ),
    );
    final anchor = state.anchorOf(clue);
    if (anchor == null) return;
    try {
      final riddles = await api.riddles(anchor.id, age: state.family.childAge);
      if (!isClosed && state.selected == index) {
        emit(state.copyWith(riddles: riddles.take(3).toList()));
      }
    } on PpApiError catch (e) {
      AppLogger.warning('Riddles: ${e.code}', name: 'PpHunt');
    }
  }

  void startMove(int index) => emit(
    state.copyWith(
      moving: () => index,
      selected: () => index,
      layerId: state.clues[index].layer,
      message: () => 'Ketuk tempat baru untuk titik ${index + 1}.',
    ),
  );

  void remove(int index) {
    if (index < 0 || index >= state.clues.length) return;
    emit(
      state.copyWith(
        selected: () => null,
        moving: () => null,
        riddles: const [],
        message: () => null,
      ),
    );
    _setClues([...state.clues]..removeAt(index));
  }

  void _setClues(List<Clue> clues) {
    emit(state.copyWith(hunt: state.hunt!.copyWith(clues: renumber(clues))));
    _validate();
    unawaited(_keepDraft());
  }

  void _updateSelected(Clue Function(Clue) change) {
    final index = state.selected;
    if (index == null || state.selectedClue == null) return;
    _setClues([...state.clues]..[index] = change(state.clues[index]));
  }

  /// Nothing typed is lost, even without a network.
  Future<void> _keepDraft() async {
    final hunt = state.hunt;
    if (hunt != null) await hunts.put(hunt, dirty: true);
  }

  void pickRiddle(PpRiddle riddle) => _updateSelected(
    (c) => c.copyWith(
      riddleId: riddle.id,
      riddleText: riddle.text,
      riddleAudioUrl: riddle.audioUrl,
      clearText: true,
    ),
  );

  void setText(String raw) {
    final text = raw.length > maxText ? raw.substring(0, maxText) : raw;
    _updateSelected(
      (c) => text.trim().isEmpty
          ? c.copyWith(clearText: true)
          : c.copyWith(text: text, clearRiddle: true),
    );
  }

  /// The clue as it is shown and read, door line first.
  String textOf(Clue clue) {
    final index = state.clues.indexWhere((c) => c.id == clue.id);
    final previous = index > 0 ? state.clues[index - 1] : null;
    final crosses = previous != null && previous.layer != clue.layer;
    return clueText(
      body: clue.body,
      layer: clue.layer,
      crossesDoor: crosses ? clue.crossesDoor ?? 'door_front' : null,
    );
  }

  /// Plays the parent's recording, else reads the text aloud.
  Future<void> listen(Clue clue) async {
    final hunt = state.hunt;
    if (hunt == null) return;
    final file =
        await hunts.voiceFile(hunt.id, clue) ??
        await hunts.riddleFile(hunt.id, clue);
    if (file != null) {
      await audio.playFile(file.path);
    } else {
      await tts.speak(textOf(clue));
    }
  }

  void applyIdeaToMap(PpIdea idea) {
    if (idea.locked) {
      emit(state.copyWith(premiumNeeded: true));
      return;
    }
    var clues = applyIdea(
      doc: state.doc!,
      pack: state.pack!.components,
      steps: idea.steps,
      newId: newId,
    );
    final max = state.family.maxClues + 1;
    if (clues.length > max) {
      clues = [...clues.take(max - 1), clues.last];
    }
    if (clues.isEmpty) {
      emit(
        state.copyWith(
          message: () => 'Benda untuk ide ini belum ada di petamu.',
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        selected: () => null,
        riddles: const [],
        message: () => null,
      ),
    );
    _setClues(clues);
  }

  /// In role swap the parent passes the gate again before the checklist.
  Future<void> unlockChecklist(AskGate ask) async {
    gate.invalidate();
    if (await ask() != null && !isClosed) {
      emit(state.copyWith(checklistLocked: false));
    }
  }

  void tick(int index) {
    if (state.checklistLocked || state.hunt == null) return;
    emit(
      state.copyWith(
        hunt: state.hunt!.copyWith(
          checklist: state.hunt!.checklist.toggle(index),
        ),
      ),
    );
    unawaited(_keepDraft());
  }

  void _validate({ValidationMode mode = ValidationMode.save}) {
    final hunt = state.hunt, doc = state.doc, pack = state.pack;
    if (hunt == null || doc == null || pack == null || _filter == null) return;
    final result = HuntValidator.validate(
      doc: doc,
      clues: hunt.clues,
      checklist: hunt.checklist,
      pack: pack.components,
      maxClues: state.family.maxClues,
      mode: mode,
      filter: _filter!,
    );
    emit(state.copyWith(problems: result.problems));
  }

  String _words(Object? code, int? position, String? detail) =>
      PpStrings.problem('$code', position: position, detail: detail);

  /// Sends the hunt, keeping the map revision current. Returns false when it
  /// was not stored.
  Future<bool> _send(AskGate ask, {bool retry = true}) async {
    var hunt = state.hunt!;
    await sync.syncMap(mapId);
    final map = await store.get(mapId);
    if (map == null) {
      emit(state.copyWith(missing: true));
      return false;
    }
    hunt = hunt.copyWith(mapRev: map.baseRev);
    try {
      if (hunt.rev == 0) {
        final created = await hunts.create(
          mapId: mapId,
          id: hunt.id,
          title: hunt.title,
          createdBy: hunt.createdBy,
          ask: ask,
        );
        hunt = hunt.copyWith(rev: created.rev);
      }
      final result = await hunts.save(hunt, ask);
      if (isClosed) return false;
      emit(
        state.copyWith(
          hunt: result.hunt,
          doc: map.doc,
          offline: false,
          message: () => null,
          problems: [
            for (final p in result.problems) HuntProblem.fromJson(p),
          ],
        ),
      );
      return true;
    } on PpApiError catch (e) {
      if (isClosed) return false;
      if (e.code == 'MAP_REV_STALE' && retry) {
        await sync.syncAll();
        return _send(ask, retry: false);
      }
      if (e.code == 'REV_CONFLICT') {
        emit(
          state.copyWith(
            conflict: () => Hunt.fromJson(asJson(e.data['server'])),
          ),
        );
        return false;
      }
      _failed(e);
      return false;
    }
  }

  void _failed(PpApiError e) => emit(
    state.copyWith(
      offline: e.offline,
      message: () => e.offline ? PpStrings.huntOffline : PpStrings.generic,
    ),
  );

  Future<void> _busy(Future<void> Function() work) async {
    if (state.busy || state.hunt == null) return;
    emit(state.copyWith(busy: true));
    try {
      await work();
    } on GateCancelled {
      // The draft stays on the phone.
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  Future<void> save(AskGate ask) => _busy(() async {
    if (await _send(ask)) {
      emit(state.copyWith(message: () => 'Tersimpan.'));
    }
  });

  Future<void> makeReady(AskGate ask) async {
    if (!state.canMakeReady) return;
    await _busy(() => _makeReady(ask));
  }

  Future<void> _makeReady(AskGate ask) async {
    if (!await _send(ask)) return;
    try {
      final ready = await hunts.ready(state.hunt!, ask);
      if (!isClosed) emit(state.copyWith(hunt: ready, done: true));
    } on PpApiError catch (e) {
      if (isClosed) return;
      if (e.code == 'HUNT_INVALID') {
        final problems = [
          for (final p in asJsonList(e.data['problems']))
            HuntProblem.fromJson(p),
        ];
        emit(
          state.copyWith(
            problems: problems,
            premiumNeeded: problems.any((p) => p.code == 'PREMIUM_REQUIRED'),
            message: () => problems.isEmpty
                ? PpStrings.generic
                : _words(
                    problems.first.code,
                    problems.first.position,
                    problems.first.detail,
                  ),
          ),
        );
      } else {
        _failed(e);
      }
    }
  }

  /// "Perburuan ini diubah di HP lain": take the server's, or keep this one.
  Future<void> resolveConflict({required bool useServer}) async {
    final server = state.conflict;
    if (server == null) return;
    final next = useServer ? server : state.hunt!.copyWith(rev: server.rev);
    emit(
      state.copyWith(
        hunt: next,
        conflict: () => null,
        selected: () => null,
        riddles: const [],
      ),
    );
    await hunts.put(next, dirty: !useServer);
    _validate();
  }

  Future<void> startRecording(AskGate ask) async {
    // A child's voice is never recorded (design G10).
    if (roleSwap || state.recording || state.selectedClue == null) return;
    if (!await recorder.start()) {
      emit(state.copyWith(message: () => 'Izinkan mikrofon untuk merekam.'));
      return;
    }
    _ask = ask;
    emit(
      state.copyWith(recording: true, recordSeconds: 0, message: () => null),
    );
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final seconds = state.recordSeconds + 1;
      emit(state.copyWith(recordSeconds: seconds));
      if (seconds >= maxRecording.inSeconds) unawaited(stopRecording());
    });
  }

  Future<void> stopRecording() async {
    if (!state.recording) return;
    _recordTimer?.cancel();
    final index = state.selected;
    final ask = _ask;
    emit(state.copyWith(recording: false));
    final bytes = await recorder.stop();
    if (bytes == null || index == null || ask == null) return;
    final clueId = state.clues[index].id;
    await _busy(() async {
      // The clue must exist on the server before it can hold a voice.
      if (!await _send(ask)) return;
      try {
        await hunts.uploadVoice(clueId, bytes, ask);
        await _refetch();
      } on PpApiError catch (e) {
        if (isClosed) return;
        if (e.code == 'VOICE_INVALID') {
          emit(
            state.copyWith(
              message: () => 'Rekaman belum bisa dipakai. Coba rekam lagi.',
            ),
          );
        } else {
          _failed(e);
        }
      }
    });
  }

  Future<void> deleteVoice(AskGate ask) => _busy(() async {
    final clue = state.selectedClue;
    if (clue == null || !clue.hasVoice) return;
    try {
      await hunts.deleteVoice(clue.id, ask);
      await _refetch();
    } on PpApiError catch (e) {
      if (!isClosed) _failed(e);
    }
  });

  /// Voice changes move the hunt's revision and status on the server.
  Future<void> _refetch() async {
    final hunt = await hunts.fetch(state.hunt!.id);
    await hunts.download(hunt);
    if (isClosed) return;
    emit(state.copyWith(hunt: hunt));
    _validate();
  }

  @override
  Future<void> close() async {
    _recordTimer?.cancel();
    if (state.recording) await recorder.cancel();
    await tts.stop();
    await audio.stop();
    return super.close();
  }
}
