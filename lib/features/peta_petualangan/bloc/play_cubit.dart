import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite/sqflite.dart';

import '../data/play_queue.dart';
import '../data/pp_db.dart';
import '../data/pp_family.dart';
import '../data/pp_ids.dart';
import '../data/pp_media_io.dart';
import '../data/pp_models.dart';
import '../data/trophy_sink.dart';
import '../domain/play_machine.dart';
import 'play_source.dart';

export 'play_source.dart';

/// What the end screen shows.
class PlayResult {
  final String title;

  /// Riddle clues found, without the treasure.
  final int clues;
  final int minutes;
  final int trophyNumber;

  const PlayResult({
    required this.title,
    required this.clues,
    required this.minutes,
    required this.trophyNumber,
  });
}

class PlayViewState {
  final bool loading;

  /// Not playable: gone, ended, or a pin must be moved first.
  final bool missing;

  /// A friend's hunt that its owner is changing.
  final bool updating;
  final PlayHunt? hunt;
  final PpFamily family;
  final PlayState? play;
  final bool tilted;
  final bool help;
  final PlayResult? result;

  const PlayViewState({
    this.loading = true,
    this.missing = false,
    this.updating = false,
    this.hunt,
    this.family = const PpFamily(),
    this.play,
    this.tilted = false,
    this.help = false,
    this.result,
  });

  int get total => hunt?.clues.length ?? 0;

  PlayClue? get clue =>
      play == null || hunt == null ? null : hunt!.clues[play!.i - 1];

  String get layerId => clue?.layer ?? 'luar';

  String get layerLabel =>
      layerId == 'dalam' ? '⌂ Di dalam rumah' : '✿ Di halaman';

  // The map is told only what was found (R4.1): never the current or later
  // clues.
  List<PlayClue> get _foundClues =>
      hunt?.clues.take(play?.found ?? 0).toList() ?? const [];

  List<Point<int>> get foundCells => [
    for (final c in _foundClues)
      if (c.layer == layerId) Point(c.x, c.y),
  ];

  /// The child stands at the last find, when it is on this layer.
  Point<int>? get avatar {
    final found = _foundClues;
    if (found.isEmpty || found.last.layer != layerId) return null;
    return Point(found.last.x, found.last.y);
  }

  PlayViewState copyWith({
    bool? loading,
    bool? missing,
    PlayHunt? hunt,
    PpFamily? family,
    PlayState? play,
    bool? tilted,
    bool? help,
    PlayResult? result,
  }) => PlayViewState(
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    updating: updating,
    hunt: hunt ?? this.hunt,
    family: family ?? this.family,
    play: play ?? this.play,
    tilted: tilted ?? this.tilted,
    help: help ?? this.help,
    result: result ?? this.result,
  );
}

class PlayCubit extends Cubit<PlayViewState> {
  static const moveDelay = Duration(seconds: 3);

  final Future<PlayHunt?> Function(PpFamily family) source;
  final PpDb db;
  final PlayQueue plays;
  final TrophySink trophies;
  final PpFamilySource families;
  final PpAudio audio;
  final PpTts tts;
  final DateTime Function() clock;
  final String Function() newId;

  late PlayMachine _machine;
  DateTime? _startedAt;
  Timer? _move;
  StreamSubscription<(String, String)>? _gone;
  Future<void> _writes = Future.value();

  PlayCubit({
    required this.source,
    required this.db,
    required this.plays,
    required this.trophies,
    required this.families,
    required this.audio,
    required this.tts,
    this.clock = DateTime.now,
    String Function()? newId,
  }) : newId = newId ?? uuidV4,
       super(const PlayViewState());

  /// Resumes today's play or starts a new one (R4.9).
  Future<void> load({bool restart = false}) async {
    final family = await families.load();
    final hunt = await source(family);
    if (isClosed) return;
    if (hunt == null) {
      emit(state.copyWith(loading: false, missing: true));
      return;
    }
    _machine = PlayMachine(
      crossesDoor: [for (final c in hunt.clues) c.crossesDoor],
      newPlayId: newId,
      clock: clock,
    );
    final saved = restart ? null : await _saved(hunt.key);
    var play = _machine.resume(saved?.$1);
    // A finished hunt starts again.
    if (play.phase == PlayPhase.done) play = _machine.start();
    final fresh = play.playId != saved?.$1.playId;
    _startedAt = fresh ? clock() : saved!.$2;
    if (isClosed) return;
    if (hunt.shareId != null) {
      // The server may refuse the start: the share ended or is paused.
      _gone ??= plays.gone.listen((event) {
        final (shareId, code) = event;
        if (shareId != hunt.shareId || isClosed) return;
        _move?.cancel();
        unawaited(audio.stop());
        unawaited(tts.stop());
        emit(
          PlayViewState(
            loading: false,
            missing: true,
            updating: code == 'SHARE_PAUSED',
          ),
        );
      });
    }
    emit(
      PlayViewState(
        loading: false,
        hunt: hunt,
        family: family,
        play: play,
        tilted: state.tilted,
      ),
    );
    await _persist(hunt.key, play);
    if (fresh) {
      await plays.start(
        huntId: hunt.huntId,
        shareId: hunt.shareId,
        playId: play.playId,
        childId: hunt.childId,
        at: _startedAt!,
      );
    }
    unawaited(plays.flush());
    _scheduleMove(play);
  }

  Future<(PlayState, DateTime)?> _saved(String key) async {
    final rows = await (await db.database).query(
      'play_state',
      where: 'hunt_key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    try {
      final json = asJson(jsonDecode(rows.first['json'] as String));
      return (
        PlayState.fromJson(json),
        DateTime.tryParse(json['started_at'] as String? ?? '') ?? clock(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(String key, PlayState play) {
    final json = jsonEncode({
      ...play.toJson(),
      'started_at': _startedAt!.toIso8601String(),
    });
    return _writes = _writes.then(
      (_) async => (await db.database).insert('play_state', {
        'hunt_key': key,
        'json': json,
      }, conflictAlgorithm: ConflictAlgorithm.replace),
    );
  }

  void _scheduleMove(PlayState play) {
    _move?.cancel();
    if (play.phase == PlayPhase.move) {
      _move = Timer(moveDelay, () => unawaited(send(PlayEvent.moveDone)));
    }
  }

  Future<void> send(PlayEvent event) async {
    final current = state.play, hunt = state.hunt;
    if (current == null || hunt == null) return;
    final next = _machine.apply(current, event);
    if (identical(next, current)) return;
    unawaited(audio.stop());
    unawaited(tts.stop());
    emit(state.copyWith(play: next, help: next.i == current.i && state.help));
    _scheduleMove(next);
    await _persist(hunt.key, next);
    if (next.phase == PlayPhase.done) return _finish(hunt, next);
    if (next.found > current.found) {
      await plays.progress(next.playId, next.found, clock());
      unawaited(plays.flush());
    }
  }

  Future<void> _finish(PlayHunt hunt, PlayState play) async {
    final now = clock();
    final seconds = now.difference(_startedAt!).inSeconds;
    await plays.finish(
      play.playId,
      found: play.found,
      at: now,
      durationSeconds: seconds,
      crossedLayers: hunt.clues.any((c) => c.crossesDoor),
    );
    final number = await trophies.add(
      PpTrophy(playId: play.playId, title: hunt.title, finishedAt: now),
    );
    unawaited(plays.flush());
    if (isClosed) return;
    emit(
      state.copyWith(
        result: PlayResult(
          title: hunt.title,
          clues: hunt.clues.length - 1,
          minutes: max(1, (seconds / 60).round()),
          trophyNumber: number,
        ),
      ),
    );
  }

  /// "Dengar": the recording when there is one, else the phone's voice.
  Future<void> listen() async {
    final clue = state.clue;
    if (clue == null) return;
    final recorded = await clue.audio();
    if (recorded?.path != null) {
      await audio.playFile(recorded!.path!);
    } else if (recorded?.bytes != null) {
      await audio.playBytes(recorded!.bytes!);
    } else {
      await tts.speak(clue.text);
    }
  }

  void toggleHelp() => emit(state.copyWith(help: !state.help));

  void setTilted(bool tilted) => emit(state.copyWith(tilted: tilted));

  @override
  Future<void> close() async {
    _move?.cancel();
    await _gone?.cancel();
    await audio.stop();
    await tts.stop();
    await _writes;
    return super.close();
  }
}
