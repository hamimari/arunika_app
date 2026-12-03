import 'dart:math';
import 'dart:typed_data';

import 'package:arunika_app/data/api/nature_api.dart';
import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/services/nature/journal_store.dart';
import 'package:arunika_app/services/nature/nature_errors.dart';
import 'package:dio/dio.dart';

/// Tanya Alam, from the app's side.
///
/// It owns the order of the steps that must not be reordered: a photo is
/// uploaded, then identified, and a find is written to the device before it is
/// sent, so a lost signal never loses a child's discovery.
class NatureRepository {
  final NatureApi api;
  final Future<NatureJournalStore> Function()? _store;
  final Random _random;

  NatureRepository(
    this.api, {
    Future<NatureJournalStore> Function()? store,
    Random? random,
  }) : _store = store,
       _random = random ?? Random();

  NatureJournalStore? _opened;

  Future<NatureJournalStore?> _journalStore() async {
    if (_store == null) return null;
    return _opened ??= await _store();
  }

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw NatureException.fromDio(error);
    }
  }

  Future<NatureConfig> config(String childId) =>
      _guard(() async => NatureConfig.fromJson(await api.fetchConfig(childId)));

  /// Records the acceptance and reads the config back, because the
  /// acceptance answer carries only the version that was stored.
  Future<NatureConfig> acceptTerms(String childId, String termsVersion) =>
      _guard(() async {
        await api.acceptTerms(childId, termsVersion);
        return NatureConfig.fromJson(await api.fetchConfig(childId));
      });

  /// Tells the backend a photo was refused on the device. It is best-effort:
  /// a child who is offline still gets their "coba lagi" screen.
  Future<void> reportRefused(String childId, String reason) async {
    try {
      await api.reportRefusedCapture(childId, reason);
    } catch (_) {
      // Counting is not worth an error in front of a child.
    }
  }

  /// Uploads a prepared photo and asks what it is.
  ///
  /// The upload answer decides how the bytes travel: a presigned URL goes
  /// straight to storage, otherwise they go through the backend. Either way
  /// the backend deletes the photo once it has answered.
  Future<NatureAnswer> identify(
    String childId, {
    required Uint8List jpeg,
    String groupHint = '',
    List<String> hintLabels = const [],
  }) => _guard(() async {
    final upload = await api.createUpload(childId);
    final photoKey = upload['photo_key'] as String? ?? '';
    final uploadUrl = upload['upload_url'] as String? ?? '';
    if (uploadUrl.isNotEmpty) {
      await api.putToPresignedUrl(uploadUrl, jpeg);
    } else {
      await api.uploadData(childId, photoKey, jpeg);
    }
    final answer = await api.identify(
      childId,
      photoKey: photoKey,
      groupHint: groupHint,
      hintLabels: hintLabels,
    );
    return NatureAnswer.fromJson(answer);
  });

  /// The child chose one of the offered options, or said none of them fit.
  ///
  /// The answer carries no identification id of its own, so the one being
  /// picked is carried in: the round is still the same round.
  Future<NatureAnswer> pick(
    String childId,
    String identificationId,
    String? speciesId,
  ) => _guard(
    () async => NatureAnswer.fromJson(
      await api.pick(childId, identificationId, speciesId),
      identificationId: identificationId,
    ),
  );

  Future<void> markWrong(String childId, String identificationId) async {
    try {
      await api.markWrong(childId, identificationId);
    } catch (_) {
      // A correction that does not reach us is not worth an error either.
    }
  }

  /// Saves a find. It is written to the device first and sent after, so the
  /// journal shows it even without a signal; [clientId] keeps a retry from
  /// counting twice.
  Future<NatureSaveResult?> saveToJournal(
    String childId, {
    required NatureAnswer answer,
    String placeLabel = '',
    String? clientId,
  }) async {
    final id = clientId ?? newClientId();
    final store = await _journalStore();
    final pending = PendingSave(
      clientId: id,
      childId: childId,
      identificationId: answer.identificationId,
      speciesId: answer.speciesId ?? '',
      placeLabel: placeLabel,
      name: answer.name,
      group: answer.group,
      safetyLevel: answer.safety.level,
      hasCard: answer.arCardId != null,
      foundAt: DateTime.now(),
    );
    await store?.queueSave(pending);
    try {
      final result = await api.saveToJournal(
        childId,
        clientId: id,
        identificationId: answer.identificationId,
        speciesId: answer.speciesId ?? '',
        placeLabel: placeLabel,
      );
      await store?.markSent(id);
      return NatureSaveResult.fromJson(result);
    } on DioException catch (error) {
      final mapped = NatureException.fromDio(error);
      if (!mapped.isNetwork) {
        // The backend refused it for a reason that will not change on a
        // retry, so it does not stay in the queue.
        await store?.markSent(id);
        throw mapped;
      }
      await store?.markAttempted(id);
      return null;
    }
  }

  /// Sends whatever is waiting. Called when the journal opens and after a
  /// save that could not go out.
  Future<int> syncPending(String childId) async {
    final store = await _journalStore();
    if (store == null) return 0;
    var sent = 0;
    for (final save in await store.pending(childId)) {
      try {
        await api.saveToJournal(
          childId,
          clientId: save.clientId,
          identificationId: save.identificationId,
          speciesId: save.speciesId,
          placeLabel: save.placeLabel,
        );
        await store.markSent(save.clientId);
        sent++;
      } on DioException catch (error) {
        final mapped = NatureException.fromDio(error);
        if (mapped.isNetwork) break; // Still offline; try again later.
        // Anything else will not improve by repeating it.
        await store.markSent(save.clientId);
      }
    }
    return sent;
  }

  /// The journal, with anything still waiting shown alongside.
  Future<NatureJournal> journal(String childId) async {
    final store = await _journalStore();
    await syncPending(childId);
    try {
      final payload = await api.fetchJournal(childId);
      await store?.cacheJournal(childId, payload);
      final journal = NatureJournal.fromJson(payload);
      return _withPending(journal, await store?.pending(childId) ?? const []);
    } on DioException catch (error) {
      final mapped = NatureException.fromDio(error);
      final cached = await store?.cachedJournal(childId);
      if (cached != null && mapped.isNetwork) {
        return _withPending(cached, await store?.pending(childId) ?? const []);
      }
      throw mapped;
    }
  }

  NatureJournal _withPending(NatureJournal journal, List<PendingSave> pending) {
    if (pending.isEmpty) return journal;
    final have = journal.entries.map((e) => e.speciesId).toSet();
    final extra = pending
        .where((p) => !have.contains(p.speciesId))
        .map((p) => p.toEntry());
    return NatureJournal(
      entries: [...extra, ...journal.entries],
      level: journal.level,
      found: journal.found,
      nextLevelAt: journal.nextLevelAt,
      badges: journal.badges,
      missions: journal.missions,
    );
  }

  Future<NatureMission> claimMission(String childId, String missionId) =>
      _guard(
        () async =>
            NatureMission.fromJson(await api.claimMission(childId, missionId)),
      );

  Future<void> clearForChild(String childId) async =>
      (await _journalStore())?.clear(childId);

  /// A client id for one save: the time it happened and a little randomness,
  /// which is enough to be unique per child without saying anything about
  /// them.
  String newClientId() {
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final tail = _random.nextInt(1 << 32).toRadixString(36);
    return '$now-$tail';
  }
}
