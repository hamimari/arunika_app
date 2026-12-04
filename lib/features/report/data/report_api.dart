import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

/// `/children/:childId/report*`, play events and notification preferences.
class ReportApi {
  final Dio? _dio;

  ReportApi({Dio? dio}) : _dio = dio;

  Dio get dio => _dio ?? DioClient.dio;

  Map<String, dynamic> _data(Response<dynamic> res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

  Map<String, dynamic>? _week(String? week) =>
      week == null ? null : {'week': week};

  Future<Map<String, dynamic>> weekly(String childId, {String? week}) async =>
      _data(
        await dio.get(ApiPaths.report(childId), queryParameters: _week(week)),
      );

  Future<Map<String, dynamic>> huruf(String childId, {String? week}) async =>
      _data(
        await dio.get(
          ApiPaths.reportHuruf(childId),
          queryParameters: _week(week),
        ),
      );

  Future<Map<String, dynamic>> angka(String childId, {String? week}) async =>
      _data(
        await dio.get(
          ApiPaths.reportAngka(childId),
          queryParameters: _week(week),
        ),
      );

  Future<void> postPlayEvents(
    String childId,
    List<Map<String, dynamic>> events,
  ) => dio.post(ApiPaths.playEvents(childId), data: {'events': events});

  Future<bool> weeklySummary() async =>
      _data(await dio.get(ApiPaths.notificationPreferences))['weekly_summary']
          as bool? ??
      true;

  Future<void> setWeeklySummary(bool on) =>
      dio.patch(ApiPaths.notificationPreferences, data: {'weekly_summary': on});
}
