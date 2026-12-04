import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

class NotificationApi {
  final Dio dio;

  NotificationApi({Dio? dio}) : dio = dio ?? DioClient.dio;

  /// Links this device's FCM token to the logged-in user (POST /notifications/token).
  Future<void> registerToken(String token) async {
    await dio.post(ApiPaths.notificationToken, data: {'token': token});
  }

  Future<void> markRead(String id) async {
    await dio.patch(ApiPaths.notificationRead(id));
  }
}
