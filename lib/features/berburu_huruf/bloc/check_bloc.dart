import 'dart:io';

import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

sealed class CheckEvent {
  const CheckEvent();
}

class PhotoTaken extends CheckEvent {
  final String path;
  const PhotoTaken(this.path);
}

/// The child chose one of the pictures, or none of them (null).
class WordPicked extends CheckEvent {
  final BhWord? word;
  const WordPicked(this.word);
}

class CheckRetried extends CheckEvent {
  const CheckRetried();
}

enum CheckStatus {
  aiming,
  checkingLocal,
  checkingServer,
  picking,
  right,
  otherLetter,
  unsafe,
  failed,
}

class CheckState extends Equatable {
  final CheckStatus status;
  final BhWord? word;
  final List<BhWord> choices;
  final String? photoPath;

  /// Id of the recorded check, for the "built" replay and reports.
  final String? checkId;
  final String source;

  const CheckState({
    this.status = CheckStatus.aiming,
    this.word,
    this.choices = const [],
    this.photoPath,
    this.checkId,
    this.source = 'device',
  });

  @override
  List<Object?> get props => [
    status,
    word,
    choices,
    photoPath,
    checkId,
    source,
  ];
}

/// One photo, from shutter to verdict: device first, then the server model,
/// then "Ini apa?" with three pictures.
class CheckBloc extends Bloc<CheckEvent, CheckState> {
  final BhRepository repository;
  final BhRecognizer recognizer;
  final BhPack pack;
  final BhHunt hunt;
  final String childId;
  final String Function() _newId;

  BhMatch _match = const BhMatch();
  final Set<String> _photos = {};
  final Stopwatch _watch = Stopwatch();

  CheckBloc({
    required this.repository,
    required this.recognizer,
    required this.pack,
    required this.hunt,
    required this.childId,
    String Function()? newId,
  }) : _newId = newId ?? bhUuid,
       super(const CheckState()) {
    on<PhotoTaken>(_onPhoto);
    on<WordPicked>(_onPicked);
    on<CheckRetried>((_, emit) => emit(const CheckState()));
  }

  /// The camera's temporary files go with the hunt. A photo saved to the
  /// Kamus was copied first.
  @override
  Future<void> close() {
    for (final path in _photos) {
      try {
        File(path).deleteSync();
      } on FileSystemException {
        // Already gone.
      }
    }
    return super.close();
  }

  Future<void> _onPhoto(PhotoTaken e, Emitter<CheckState> emit) async {
    if (state.status != CheckStatus.aiming) return;
    _photos.add(e.path);
    _watch
      ..reset()
      ..start();
    emit(CheckState(status: CheckStatus.checkingLocal, photoPath: e.path));
    _match = matchLabels(await recognizer.label(e.path), pack, hunt.letter);
    if (_match.word != null) {
      return _finish(emit, _match.word, 'device', e.path, _match.confidence);
    }

    final candidates = candidatesFor(_match, pack, hunt.letter);
    if (candidates.isNotEmpty) {
      emit(CheckState(status: CheckStatus.checkingServer, photoPath: e.path));
      final jpeg = await recognizer.prepareUpload(e.path);
      if (jpeg != null) {
        final res = await repository.serverCheck(childId, hunt.id, jpeg, [
          for (final w in candidates) w.id,
        ]);
        final word = res == null ? null : pack.byId(res.wordId);
        if (word != null) {
          return _finish(emit, word, 'server', e.path, res!.confidence);
        }
      }
    }

    final choices = candidates.where((w) => !w.unsafe).take(3).toList();
    if (choices.isEmpty) return _finish(emit, null, 'picker', e.path, null);
    emit(
      CheckState(
        status: CheckStatus.picking,
        choices: choices,
        photoPath: e.path,
        source: 'picker',
      ),
    );
  }

  Future<void> _onPicked(WordPicked e, Emitter<CheckState> emit) async {
    if (state.status != CheckStatus.picking) return;
    await _finish(emit, e.word, 'picker', state.photoPath, null);
  }

  Future<void> _finish(
    Emitter<CheckState> emit,
    BhWord? word,
    String source,
    String? path,
    double? confidence,
  ) async {
    _watch.stop();
    final status = word == null
        ? CheckStatus.failed
        : word.unsafe
        ? CheckStatus.unsafe
        : word.letter == hunt.letter
        ? CheckStatus.right
        : CheckStatus.otherLetter;
    final id = _newId();
    // The verdict shows at once; recording may wait for the network.
    emit(
      CheckState(
        status: status,
        word: word,
        photoPath: path,
        checkId: id,
        source: source,
      ),
    );
    await repository.recordCheck(
      childId,
      id: id,
      huntId: hunt.id,
      source: source,
      wordId: word?.id,
      confidence: confidence,
      unmatchedLabels: _match.unmatched,
      latencyMs: _watch.elapsedMilliseconds,
    );
  }
}
