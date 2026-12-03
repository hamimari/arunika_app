import 'package:arunika_app/config/app_config.dart';
import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

/// Masuk dengan Google, re-auth and sign-in methods
/// (backend `google_auth_handler.go`, `login_methods_handler.go`).
class GoogleAuthApi {
  /// No session yet: /auth/google, /auth/google/link, /auth/complete-signup.
  final Dio dio;

  /// Acts as the signed-in user.
  final Dio authenticatedDio;

  static const reauthHeader = 'X-Reauth-Token';

  GoogleAuthApi({Dio? dio, Dio? authenticatedDio})
    : dio = dio ?? Dio(BaseOptions(baseUrl: AppConfig.baseUrl)),
      authenticatedDio = authenticatedDio ?? DioClient.dio;

  Future<Map<String, dynamic>> signIn(String idToken) async {
    final res = await dio.post(
      ApiPaths.googleSignIn,
      data: {'id_token': idToken},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> completeSignup(Map<String, dynamic> body) async {
    final res = await dio.post(ApiPaths.googleCompleteSignup, data: body);
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> link(String linkTicket, String password) async {
    final res = await dio.post(
      ApiPaths.googleLink,
      data: {'link_ticket': linkTicket, 'password': password},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> reauth({String? password, String? idToken}) async {
    final res = await authenticatedDio.post(
      ApiPaths.reauth,
      data: {
        if (password != null) 'password': password,
        if (idToken != null) 'id_token': idToken,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> loginMethods() async {
    final res = await authenticatedDio.get(ApiPaths.loginMethods);
    return (res.data as Map<String, dynamic>)['data'] as List<dynamic>? ??
        const [];
  }

  Future<void> linkGoogle(String idToken) async {
    await authenticatedDio.post(
      ApiPaths.loginMethodGoogle,
      data: {'id_token': idToken},
    );
  }

  Future<void> unlink(String provider, String reauthToken) async {
    await authenticatedDio.delete(
      ApiPaths.loginMethod(provider),
      options: Options(headers: {reauthHeader: reauthToken}),
    );
  }

  Future<void> setPassword(String newPassword, {String? reauthToken}) async {
    await authenticatedDio.post(
      ApiPaths.userPassword,
      data: {'new_password': newPassword},
      options: Options(
        headers: {if (reauthToken != null) reauthHeader: reauthToken},
      ),
    );
  }
}
