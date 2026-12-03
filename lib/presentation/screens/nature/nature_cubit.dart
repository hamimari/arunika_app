import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/services/nature/nature_errors.dart';
import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:arunika_app/services/nature/photo_pipeline.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where the child is in one round of Tanya Alam.
enum NatureStage {
  /// Reading the config: whether the feature is on, bought and accepted.
  loading,

  /// Not a subscriber: the locked preview, with no buy button for the child.
  locked,

  /// A subscriber who has not accepted the terms yet (or the version moved).
  needsConsent,

  /// Ready to take a photo.
  ready,

  /// Checking the photo on the device, then uploading and identifying.
  working,

  /// An answer is on screen.
  answered,

  /// The photo was refused before it left the device.
  refused,

  /// Nothing more today.
  quotaReached,

  /// Something went wrong.
  error,
}

class NatureState extends Equatable {
  final NatureStage stage;
  final NatureConfig? config;
  final NatureAnswer? answer;

  /// Why the last photo was refused, one of [RefusalReason].
  final String? refusal;

  /// Set when the round ended in a way the child should hear about.
  final NatureBlock? block;

  /// True while the answer is being saved to the journal.
  final bool saving;
  final NatureSaveResult? saved;

  /// True when the find was kept on the device because the backend could not
  /// be reached. The journal shows it, and it is sent later.
  final bool savedOffline;

  const NatureState({
    this.stage = NatureStage.loading,
    this.config,
    this.answer,
    this.refusal,
    this.block,
    this.saving = false,
    this.saved,
    this.savedOffline = false,
  });

  int get remainingToday => config?.remainingToday ?? 0;

  NatureState copyWith({
    NatureStage? stage,
    NatureConfig? config,
    NatureAnswer? answer,
    String? refusal,
    NatureBlock? block,
    bool? saving,
    NatureSaveResult? saved,
    bool? savedOffline,
    bool clearAnswer = false,
    bool clearSaved = false,
  }) => NatureState(
    stage: stage ?? this.stage,
    config: config ?? this.config,
    answer: clearAnswer ? null : (answer ?? this.answer),
    // Kept rather than cleared: a second copyWith (a failed save on top of a
    // block, say) must not quietly lose why the round stopped.
    refusal: refusal ?? this.refusal,
    block: block ?? this.block,
    saving: saving ?? this.saving,
    saved: clearSaved ? null : (saved ?? this.saved),
    savedOffline: clearSaved ? false : (savedOffline ?? this.savedOffline),
  );

  @override
  List<Object?> get props => [
    stage,
    config,
    answer,
    refusal,
    block,
    saving,
    saved,
    savedOffline,
  ];
}

/// One round of Tanya Alam: check the photo here, ask the backend, show what
/// came back, and save it if the child wants to keep it.
///
/// The on-device checks are not a nicety: a photo with a face in it, or one
/// with nothing natural in it, is never uploaded, and the quota is only spent
/// on a photo that passed them.
class NatureCubit extends Cubit<NatureState> {
  final NatureRepository repository;
  final String childId;

  /// The largest face in a file, as a fraction of its area; injected so the
  /// capture flow can be tested without ML Kit.
  final Future<double> Function(String path, {int? width, int? height})
  largestFaceArea;

  /// Coarse labels for a file, likewise.
  final Future<Map<String, double>> Function(String path) labelPhoto;

  /// Decoding, resizing and measuring, normally in an isolate.
  final Future<PreparedPhoto> Function(Uint8List bytes) prepare;

  NatureCubit({
    required this.repository,
    required this.childId,
    required this.largestFaceArea,
    required this.labelPhoto,
    Future<PreparedPhoto> Function(Uint8List bytes)? prepare,
  }) : prepare = prepare ?? preparePhoto,
       super(const NatureState());

  Future<void> load() async {
    emit(state.copyWith(stage: NatureStage.loading));
    try {
      final config = await repository.config(childId);
      emit(state.copyWith(stage: _stageFor(config), config: config));
    } on NatureException catch (error) {
      emit(_forBlock(error.block));
    }
  }

  NatureStage _stageFor(NatureConfig config) {
    if (!config.enabled) return NatureStage.locked;
    if (!config.purchased) return NatureStage.locked;
    if (!config.consentAccepted) return NatureStage.needsConsent;
    if (config.remainingToday <= 0) return NatureStage.quotaReached;
    return NatureStage.ready;
  }

  NatureState _forBlock(NatureBlock block) {
    switch (block) {
      case NatureBlock.purchaseRequired:
      case NatureBlock.disabled:
        return state.copyWith(stage: NatureStage.locked, block: block);
      case NatureBlock.consentRequired:
        return state.copyWith(stage: NatureStage.needsConsent, block: block);
      case NatureBlock.quotaReached:
      case NatureBlock.rateLimited:
        return state.copyWith(stage: NatureStage.quotaReached, block: block);
      default:
        return state.copyWith(stage: NatureStage.error, block: block);
    }
  }

  /// Records that the family accepted the terms, then goes back to the camera.
  Future<void> acceptTerms() async {
    final version = state.config?.termsVersion ?? '';
    try {
      final config = await repository.acceptTerms(childId, version);
      emit(state.copyWith(stage: _stageFor(config), config: config));
    } on NatureException catch (error) {
      emit(_forBlock(error.block));
    }
  }

  /// Takes one photo through the whole round.
  ///
  /// The order matters and is the point of this method: prepare, then the
  /// face check, then quality and labels, and only then the upload. Nothing
  /// leaves the device until every check has passed.
  Future<void> submitPhoto(Uint8List bytes, {required String path}) async {
    emit(
      state.copyWith(stage: NatureStage.working, saved: null, clearSaved: true),
    );
    try {
      final prepared = await prepare(bytes);
      if (prepared.jpeg.isEmpty) {
        return _refuse(RefusalReason.notNature);
      }

      // A face stops the round before anything is uploaded. If the detector
      // itself fails, the photo is refused rather than sent: a failed check is
      // not a passed one.
      double faceArea;
      try {
        faceArea = await largestFaceArea(
          path,
          width: prepared.width,
          height: prepared.height,
        );
      } catch (error, stack) {
        AppLogger.error(
          'nature face check failed',
          error: error,
          stackTrace: stack,
        );
        return _refuse(RefusalReason.face);
      }

      // Labels are only a hint, so a labeller that fails leaves the photo
      // unlabelled rather than refused; the backend then routes it as unknown.
      Map<String, double> labels;
      try {
        labels = await labelPhoto(path);
      } catch (error, stack) {
        AppLogger.error(
          'nature labelling failed',
          error: error,
          stackTrace: stack,
        );
        labels = const {};
      }

      final device = state.config?.device ?? const NatureDeviceConfig();
      final decision = decidePhoto(
        largestFaceArea: faceArea,
        quality: prepared.quality,
        labels: labels,
        // The thresholds come from the backend, so an evaluation can tune
        // them from the backoffice without shipping an app.
        thresholds: PhotoCheckThresholds(
          minSharpness: device.blurVarianceMin,
          minBrightness: device.brightnessMin,
          minLabelConfidence: device.labelConfidence,
          maxFaceArea: device.faceAreaMin,
        ),
      );
      if (!decision.allowed) {
        return _refuse(decision.refusal!);
      }

      final answer = await repository.identify(
        childId,
        jpeg: prepared.jpeg,
        groupHint: decision.groupHint,
        hintLabels: decision.hintLabels,
      );
      // The backend counts the day, so its number wins over counting here.
      final config = state.config;
      emit(
        state.copyWith(
          stage: NatureStage.answered,
          answer: answer,
          config: config?.copyWith(remainingToday: answer.remainingToday),
        ),
      );
    } on NatureException catch (error) {
      emit(_forBlock(error.block));
    } catch (error, stack) {
      AppLogger.error(
        'nature identify failed',
        error: error,
        stackTrace: stack,
      );
      emit(
        state.copyWith(stage: NatureStage.error, block: NatureBlock.unknown),
      );
    }
  }

  Future<void> _refuse(String reason) async {
    emit(state.copyWith(stage: NatureStage.refused, refusal: reason));
    await repository.reportRefused(childId, reason);
  }

  /// The child picked one of the other options, or said none of them fit.
  Future<void> pickOption(String? speciesId) async {
    final answer = state.answer;
    if (answer == null) return;
    emit(state.copyWith(stage: NatureStage.working));
    try {
      final picked = await repository.pick(
        childId,
        answer.identificationId,
        speciesId,
      );
      emit(state.copyWith(stage: NatureStage.answered, answer: picked));
    } on NatureException catch (error) {
      emit(_forBlock(error.block));
    }
  }

  /// "Bukan ini" on an answer the child was told, not asked.
  Future<void> reportWrong() async {
    final answer = state.answer;
    if (answer == null) return;
    await repository.markWrong(childId, answer.identificationId);
  }

  /// Keeps the find. A save that cannot reach the backend is kept on the
  /// device and sent later, so the child still sees it in their journal.
  Future<void> saveToJournal({String placeLabel = ''}) async {
    final answer = state.answer;
    if (answer == null || !answer.canSave) return;
    emit(state.copyWith(saving: true));
    try {
      final result = await repository.saveToJournal(
        childId,
        answer: answer,
        placeLabel: placeLabel,
      );
      // A null result means it is kept on the device: the child is told it is
      // saved, because it is, and it goes out when there is a signal again.
      emit(
        state.copyWith(
          saving: false,
          saved: result,
          savedOffline: result == null,
        ),
      );
    } on NatureException catch (error) {
      emit(_forBlock(error.block).copyWith(saving: false));
    }
  }

  /// Back to the camera for another photo.
  void again() {
    final config = state.config;
    emit(
      NatureState(
        stage: config == null ? NatureStage.loading : _stageFor(config),
        config: config,
      ),
    );
  }
}
