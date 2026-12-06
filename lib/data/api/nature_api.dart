import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

/// `/children/:childId/nature/*` — Tanya Alam.
///
/// Every call carries `X-Device-Id`, which the backend uses to cap how many
/// photos one device may send across accounts. It is a random id kept on the
/// device; it says nothing about the child.
class NatureApi {
  final Dio dio;
  final Future<String> Function() deviceId;

  NatureApi({Dio? dio, required this.deviceId}) : dio = dio ?? DioClient.dio;

  Future<Options> _options() async =>
      Options(headers: {'X-Device-Id': await deviceId()});

  Future<Map<String, dynamic>> fetchConfig(String childId) async {
    final res = await dio.get(
      ApiPaths.natureConfig(childId),
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  /// Records acceptance of the Tanya Alam terms for this account. The answer
  /// carries only the version that was recorded.
  Future<String> acceptTerms(String childId, String termsVersion) async {
    final res = await dio.post(
      ApiPaths.natureConsent(childId),
      data: {'terms_version': termsVersion},
      options: await _options(),
    );
    final data = res.data['data'] as Map<String, dynamic>?;
    return data?['terms_version'] as String? ?? termsVersion;
  }

  /// Tells the backend the app refused a photo before sending it (a face, too
  /// blurry, nothing natural in it). No photo is uploaded, and the quota is
  /// not touched; it is only counted so the thresholds can be tuned.
  Future<void> reportRefusedCapture(String childId, String reason) async {
    await dio.post<void>(
      ApiPaths.natureRefused(childId),
      data: {'reason': reason},
      options: await _options(),
    );
  }

  /// Asks for a place to put the photo. The answer is either a presigned PUT
  /// (`upload_url`) or an instruction to post the bytes to the backend.
  Future<Map<String, dynamic>> createUpload(String childId) async {
    final res = await dio.post(
      ApiPaths.natureUploads(childId),
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  /// Uploads the bytes to a presigned URL. This one goes straight to storage,
  /// so it carries no app headers and no credentials.
  Future<void> putToPresignedUrl(
    String uploadUrl,
    List<int> bytes, {
    String contentType = 'image/jpeg',
  }) async {
    await Dio().put<void>(
      uploadUrl,
      data: Stream.fromIterable([bytes]),
      options: Options(
        headers: {
          Headers.contentTypeHeader: contentType,
          Headers.contentLengthHeader: bytes.length,
        },
      ),
    );
  }

  /// Sends the bytes through the backend, for deployments without presigned
  /// uploads (local development and the test environment). The body is the
  /// photo itself and the key travels in the query, which is what the
  /// endpoint reads.
  Future<void> uploadData(
    String childId,
    String photoKey,
    List<int> bytes,
  ) async {
    final options = await _options();
    await dio.post<void>(
      ApiPaths.natureUploadData(childId),
      queryParameters: {'key': photoKey},
      data: Stream.fromIterable([bytes]),
      options: options.copyWith(
        headers: {
          ...?options.headers,
          Headers.contentTypeHeader: 'image/jpeg',
          Headers.contentLengthHeader: bytes.length,
        },
      ),
    );
  }

  /// Identifies an uploaded photo. [groupHint] and [hintLabels] come from the
  /// on-device labels; the backend uses them to pick a provider and to raise
  /// the safety floor, never to name anything.
  Future<Map<String, dynamic>> identify(
    String childId, {
    required String photoKey,
    String groupHint = '',
    List<String> hintLabels = const [],
  }) async {
    final res = await dio.post(
      ApiPaths.natureIdentify(childId),
      data: {
        'photo_key': photoKey,
        if (groupHint.isNotEmpty) 'group_hint': groupHint,
        if (hintLabels.isNotEmpty) 'hint_labels': hintLabels,
      },
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  /// The child picked one of the offered options ("Bukan ini?"), or said none
  /// of them fit, which is `none` rather than a missing species.
  Future<Map<String, dynamic>> pick(
    String childId,
    String identificationId,
    String? speciesId,
  ) async {
    final res = await dio.post(
      ApiPaths.natureIdentifyPick(childId, identificationId),
      data: {
        if (speciesId != null) 'species_id': speciesId,
        'none': speciesId == null,
      },
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  /// The child said the answer was wrong. Nothing changes on screen; it is
  /// how the writing team finds entries to fix.
  Future<void> markWrong(String childId, String identificationId) async {
    await dio.post<void>(
      ApiPaths.natureIdentifyWrong(childId, identificationId),
      options: await _options(),
    );
  }

  /// Saves a find to the journal. [clientId] makes it idempotent, so a retry
  /// after a lost answer cannot create a second entry or a second badge.
  Future<Map<String, dynamic>> saveToJournal(
    String childId, {
    required String clientId,
    required String identificationId,
    required String speciesId,
    String placeLabel = '',
  }) async {
    final res = await dio.post(
      ApiPaths.natureJournal(childId),
      data: {
        'client_id': clientId,
        'identification_id': identificationId,
        'species_id': speciesId,
        if (placeLabel.isNotEmpty) 'place_label': placeLabel,
      },
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> fetchJournal(String childId) async {
    final res = await dio.get(
      ApiPaths.natureJournal(childId),
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> claimMission(
    String childId,
    String missionId,
  ) async {
    final res = await dio.post(
      ApiPaths.natureMissionClaim(childId, missionId),
      options: await _options(),
    );
    return res.data['data'] as Map<String, dynamic>;
  }
}
