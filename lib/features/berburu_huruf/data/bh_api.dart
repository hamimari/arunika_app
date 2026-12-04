import 'dart:typed_data';

import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

/// The pack response: `body` is null when the server answered 304.
class BhPackResponse {
  final Map<String, dynamic>? body;
  final String? etag;

  const BhPackResponse(this.body, this.etag);
}

/// `/bh/pack` and `/children/:childId/bh/*`.
class BhApi {
  final Dio dio;

  BhApi({Dio? dio}) : dio = dio ?? DioClient.dio;

  Map<String, dynamic> _data(Response<dynamic> res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

  Future<BhPackResponse> fetchPack({String? etag}) async {
    final res = await dio.get(
      ApiPaths.bhPack,
      options: Options(
        headers: {if (etag != null) 'If-None-Match': etag},
        validateStatus: (s) => s != null && (s >= 200 && s < 300 || s == 304),
      ),
    );
    final tag = res.headers.value('etag');
    if (res.statusCode == 304) return BhPackResponse(null, tag ?? etag);
    return BhPackResponse(_data(res), tag);
  }

  Future<Map<String, dynamic>> quota(String childId) async =>
      _data(await dio.get(ApiPaths.bhQuota(childId)));

  Future<Map<String, dynamic>> startHunt(
    String childId,
    Map<String, dynamic> body,
  ) async => _data(await dio.post(ApiPaths.bhHunts(childId), data: body));

  Future<Map<String, dynamic>> serverCheck(
    String childId,
    String huntId,
    Uint8List jpeg,
    List<int> candidates,
  ) async {
    final form = FormData.fromMap({
      'hunt_id': huntId,
      'candidates': '[${candidates.join(',')}]',
      'image': MultipartFile.fromBytes(jpeg, filename: 'photo.jpg'),
    });
    return _data(await dio.post(ApiPaths.bhServerCheck(childId), data: form));
  }

  Future<void> recordCheck(String childId, Map<String, dynamic> body) =>
      dio.post(ApiPaths.bhChecks(childId), data: body);

  Future<void> report(String childId, String checkId, int? actualWordId) =>
      dio.post(
        ApiPaths.bhCheckReport(childId, checkId),
        data: {'actual_word_id': actualWordId},
      );

  Future<List<dynamic>> kamus(String childId) async {
    final res = await dio.get(ApiPaths.bhKamus(childId));
    return (res.data as Map<String, dynamic>)['data'] as List<dynamic>;
  }

  Future<void> syncKamus(String childId, List<Map<String, dynamic>> entries) =>
      dio.put(ApiPaths.bhKamus(childId), data: {'entries': entries});

  Future<void> authorizeExport(String childId) =>
      dio.post(ApiPaths.bhKamusExport(childId));

  Future<Map<String, dynamic>> parentReport(String childId) async =>
      _data(await dio.get(ApiPaths.bhReport(childId)));
}
