import 'dart:typed_data';

import 'package:arunika_app/config/app_config.dart';
import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

import '../domain/hunt.dart';
import '../domain/map_doc.dart';
import 'pp_models.dart';

/// A refused or failed `/pp` call. [code] is the backend's error code, or
/// `OFFLINE` when no answer came back. Never holds request content.
class PpApiError implements Exception, GateRefusal {
  @override
  final String code;
  final int? status;
  final Json data;

  const PpApiError(this.code, {this.status, this.data = const {}});

  factory PpApiError.from(DioException e) {
    final response = e.response;
    if (response == null) return const PpApiError('OFFLINE');
    final body = response.data;
    final data = body is Map ? asJson(body) : const <String, dynamic>{};
    return PpApiError(
      data['code'] as String? ?? 'HTTP_${response.statusCode}',
      status: response.statusCode,
      data: data,
    );
  }

  bool get offline => code == 'OFFLINE';

  /// Worth trying again later.
  bool get transient =>
      offline || status == 429 || status == 401 || (status ?? 0) >= 500;

  int get retryAfterSeconds => (data['retry_after_s'] as num?)?.toInt() ?? 3600;

  @override
  String toString() => 'PpApiError($code, $status)';
}

/// Every app route of the Peta Petualangan API (api-contract.md).
class PpApi {
  static const maxDownloadBytes = 4 * 1024 * 1024;

  final Dio? _dio;
  final Dio? _plain;
  final String? _baseUrl;

  PpApi({Dio? dio, Dio? plain, String? baseUrl})
    : _dio = dio,
      _plain = plain,
      _baseUrl = baseUrl;

  Dio get _client => _dio ?? DioClient.dio;

  /// Downloads (signed media, public files) never carry the account's token.
  late final Dio _downloads =
      _plain ??
      Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw PpApiError.from(e);
    }
  }

  Future<Object?> _get(String path, {Map<String, dynamic>? query}) => _call(
    () async => (await _client.get(path, queryParameters: query)).data['data'],
  );

  Future<Object?> _post(String path, Object? body, {String? gate}) =>
      _call(() async {
        final res = await _client.post(
          path,
          data: body,
          options: gate == null ? null : gateOptions(gate),
        );
        final data = res.data;
        return data is Map ? data['data'] : null;
      });

  Future<void> _delete(String path, {String? gate}) => _call(() async {
    await _client.delete(
      path,
      options: gate == null ? null : gateOptions(gate),
    );
  });

  // Library.
  Future<PpPackInfo?> latestPack() async {
    final data = await _get(ApiPaths.ppPackLatest);
    return data == null ? null : PpPackInfo.fromJson(asJson(data));
  }

  Future<List<PpTemplate>> templates() async => [
    for (final t in asJsonList(await _get(ApiPaths.ppTemplates)))
      PpTemplate.fromJson(t),
  ];

  Future<List<PpIdea>> ideas() async => [
    for (final i in asJsonList(await _get(ApiPaths.ppIdeas)))
      PpIdea.fromJson(i),
  ];

  Future<List<PpRiddle>> riddles(String componentId, {int? age}) async => [
    for (final r in asJsonList(
      await _get(
        ApiPaths.ppRiddles,
        query: {'component_id': componentId, if (age != null) 'age': age},
      ),
    ))
      PpRiddle.fromJson(r),
  ];

  // Maps.
  Future<PpMapList> maps() => _call(() async {
    final res = await _client.get(ApiPaths.ppMaps);
    return PpMapList([
      for (final m in asJsonList(res.data['data'])) PpMapSummary.fromJson(m),
    ], ((res.data['deleted'] as List?) ?? const []).cast<String>());
  });

  Future<PpRemoteMap> createMap({
    required String id,
    required String templateId,
    required String name,
    String? childId,
    MapDoc? doc,
  }) async => PpRemoteMap.fromJson(
    asJson(
      await _post(ApiPaths.ppMaps, {
        'id': id,
        'template_id': templateId,
        'name': name,
        'child_id': childId,
        'doc': doc?.toJson(),
      }),
    ),
  );

  Future<PpRemoteMap> getMap(String id) async =>
      PpRemoteMap.fromJson(asJson(await _get(ApiPaths.ppMap(id))));

  /// Returns the new revision. A stale [rev] throws `REV_CONFLICT` with the
  /// server copy in `data['server']`.
  Future<int> saveMap(String id, int rev, MapDoc doc) => _call(() async {
    final res = await _client.put(
      ApiPaths.ppMap(id),
      data: {'doc': doc.toJson()},
      options: Options(headers: {'If-Match': '$rev'}),
    );
    return ((res.data['data'] as Map)['rev'] as num).toInt();
  });

  Future<void> deleteMap(String id, String gate) =>
      _delete(ApiPaths.ppMap(id), gate: gate);

  Future<List<Json>> mapHunts(String mapId) async =>
      asJsonList(await _get(ApiPaths.ppMapHunts(mapId)));

  // Hunts.
  Future<Hunt> createHunt(
    String mapId, {
    required String id,
    required String title,
    required String createdBy,
    required String gate,
  }) async => Hunt.fromJson(
    asJson(
      await _post(ApiPaths.ppMapHunts(mapId), {
        'id': id,
        'title': title,
        'created_by': createdBy,
      }, gate: gate),
    ),
  );

  Future<Hunt> getHunt(String id) async =>
      Hunt.fromJson(asJson(await _get(ApiPaths.ppHunt(id))));

  /// The stored hunt plus the validator's problems and warnings.
  Future<(Hunt, List<Json>, List<Json>)> saveHunt(Hunt hunt, String gate) =>
      _call(() async {
        final res = await _client.put(
          ApiPaths.ppHunt(hunt.id),
          data: {
            'title': hunt.title,
            'map_rev': hunt.mapRev,
            'checklist': hunt.checklist.toJson(),
            'clues': [for (final c in hunt.clues) c.toInputJson()],
          },
          options: gateOptions(gate, {'If-Match': '${hunt.rev}'}),
        );
        final data = asJson(res.data['data']);
        return (
          Hunt.fromJson(asJson(data['hunt'])),
          asJsonList(data['problems']),
          asJsonList(data['warnings']),
        );
      });

  Future<Hunt> readyHunt(Hunt hunt, String gate) async => Hunt.fromJson(
    asJson(
      await _post(ApiPaths.ppHuntReady(hunt.id), {
        'rev': hunt.rev,
        'map_rev': hunt.mapRev,
      }, gate: gate),
    ),
  );

  Future<void> deleteHunt(String id, String gate) =>
      _delete(ApiPaths.ppHunt(id), gate: gate);

  // Voice.
  Future<int> uploadVoice(String clueId, Uint8List bytes, String gate) async {
    final data = asJson(
      await _post(
        ApiPaths.ppClueVoice(clueId),
        FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: 'voice.aac'),
        }),
        gate: gate,
      ),
    );
    return (data['voice_ms'] as num).toInt();
  }

  Future<void> deleteVoice(String clueId, String gate) =>
      _delete(ApiPaths.ppClueVoice(clueId), gate: gate);

  Future<String> voiceUrl(String clueId) async =>
      asJson(await _get(ApiPaths.ppClueVoice(clueId)))['url'] as String;

  /// Whether [url] may be fetched: HTTPS, or the API's own origin when the
  /// build talks to a plain-HTTP development backend.
  bool allowedDownload(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    final base = Uri.tryParse(_baseUrl ?? AppConfig.baseUrl);
    return base != null &&
        base.scheme == 'http' &&
        uri.scheme == 'http' &&
        uri.host == base.host &&
        uri.port == base.port;
  }

  /// A signed media file or a public file, at most [max] bytes.
  Future<Uint8List> download(String url, {int max = maxDownloadBytes}) {
    if (!allowedDownload(url)) {
      throw const PpApiError('BAD_URL');
    }
    return _call(() async {
      final cancel = CancelToken();
      var tooBig = false;
      try {
        final res = await _downloads.get<List<int>>(
          url,
          cancelToken: cancel,
          onReceiveProgress: (received, _) {
            if (received > max && !cancel.isCancelled) {
              tooBig = true;
              cancel.cancel();
            }
          },
          options: Options(responseType: ResponseType.bytes),
        );
        final bytes = res.data ?? const <int>[];
        if (bytes.length > max) throw const PpApiError('TOO_LARGE');
        return Uint8List.fromList(bytes);
      } on DioException {
        if (tooBig) throw const PpApiError('TOO_LARGE');
        rethrow;
      }
    });
  }

  // Plays.
  Future<void> startPlay(String huntId, Json body) async =>
      _post(ApiPaths.ppHuntPlays(huntId), body);

  Future<void> startSharePlay(String shareId, Json body) async =>
      _post(ApiPaths.ppSharePlays(shareId), body);

  Future<void> progress(String playId, Json body) async =>
      _post(ApiPaths.ppPlayProgress(playId), body);

  Future<PpTrophy?> finish(String playId, Json body) async {
    final data = await _post(ApiPaths.ppPlayFinish(playId), body);
    final trophy = data is Map ? data['trophy'] : null;
    return trophy is Map ? PpTrophy.fromJson(asJson(trophy)) : null;
  }

  Future<List<PpTrophy>> trophies() async => [
    for (final t in asJsonList(await _get(ApiPaths.ppTrophies)))
      PpTrophy.fromJson(t),
  ];

  // Sharing.
  Future<PpShareOwner> createShare(
    String huntId, {
    required bool showNickname,
    String? nickname,
    required String gate,
  }) async => PpShareOwner.fromJson(
    asJson(
      await _post(ApiPaths.ppHuntShares(huntId), {
        'show_nickname': showNickname,
        'nickname': nickname == null ? null : stripBidi(nickname),
      }, gate: gate),
    ),
  );

  Future<List<PpShareOwner>> shares() async => [
    for (final s in asJsonList(await _get(ApiPaths.ppShares)))
      PpShareOwner.fromJson(s),
  ];

  Future<PpShareOwner> share(String id) async =>
      PpShareOwner.fromJson(asJson(await _get(ApiPaths.ppShare(id))));

  Future<(String, DateTime?)> newCode(String shareId, String gate) async {
    final data = asJson(
      await _post(
        ApiPaths.ppShareCode(shareId),
        <String, dynamic>{},
        gate: gate,
      ),
    );
    return (
      data['code'] as String,
      DateTime.tryParse(data['code_expires_at'] as String? ?? ''),
    );
  }

  Future<void> invite(String shareId, String linkId, String gate) async =>
      _post(ApiPaths.ppShareInvites(shareId), {'link_id': linkId}, gate: gate);

  Future<void> decideMember(
    String shareId,
    String memberId, {
    required bool approve,
    required String gate,
  }) async => _post(
    approve
        ? ApiPaths.ppMemberApprove(shareId, memberId)
        : ApiPaths.ppMemberDecline(shareId, memberId),
    <String, dynamic>{},
    gate: gate,
  );

  Future<void> revokeShare(String id, String gate) =>
      _delete(ApiPaths.ppShare(id), gate: gate);

  Future<PpLookup> lookup(String code, String gate) async {
    final data = asJson(
      await _post(ApiPaths.ppShareLookup, {'code': code}, gate: gate),
    );
    return PpLookup(
      data['lookup_token'] as String,
      PpPreview.fromJson(asJson(data['preview'])),
    );
  }

  Future<PpShareGuest> join(
    String lookupToken,
    String familyLabel,
    String gate,
  ) async => PpShareGuest.fromJson(
    asJson(
      await _post(ApiPaths.ppShareJoin, {
        'lookup_token': lookupToken,
        'family_label': stripBidi(familyLabel),
      }, gate: gate),
    ),
  );

  Future<List<PpShareGuest>> received() async => [
    for (final s in asJsonList(await _get(ApiPaths.ppSharesReceived)))
      PpShareGuest.fromJson(s),
  ];

  Future<PpShareGuest> accept(
    String shareId,
    String familyLabel,
    String gate,
  ) async => PpShareGuest.fromJson(
    asJson(
      await _post(ApiPaths.ppShareAccept(shareId), {
        'family_label': stripBidi(familyLabel),
      }, gate: gate),
    ),
  );

  Future<void> leave(String shareId) async =>
      _post(ApiPaths.ppShareLeave(shareId), <String, dynamic>{});

  /// `{share_id, access_until, snapshot}`.
  Future<Json> snapshot(String shareId) async =>
      asJson(await _get(ApiPaths.ppShareSnapshot(shareId)));

  Future<List<PpFamilyLink>> familyLinks() async => [
    for (final l in asJsonList(await _get(ApiPaths.ppFamilyLinks)))
      PpFamilyLink.fromJson(l),
  ];

  Future<void> deleteFamilyLink(String id, String gate) =>
      _delete(ApiPaths.ppFamilyLink(id), gate: gate);
}
