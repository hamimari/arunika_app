import 'package:arunika_app/config/app_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' show DriveApi;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class DriveAuthException implements Exception {
  const DriveAuthException();

  @override
  String toString() => 'DriveAuthException';
}

/// Google sign-in for Drive (`drive.file` + `drive.appdata`), independent of
/// how the parent signed in to arunika (design D5).
class DriveAuth {
  static const scopes = [DriveApi.driveFileScope, DriveApi.driveAppdataScope];
  static const _emailKey = 'momen_drive_email';

  final String serverClientId;
  Future<void>? _initialized;

  DriveAuth({String? serverClientId})
    : serverClientId = serverClientId ?? AppConfig.googleServerClientId;

  bool get isConfigured => serverClientId.isNotEmpty;

  Future<void> _init() => _initialized ??= GoogleSignIn.instance.initialize(
    serverClientId: serverClientId,
  );

  Future<String?> email() async =>
      (await SharedPreferences.getInstance()).getString(_emailKey);

  Future<bool> isConnected() async => (await email()) != null;

  /// Shows the account picker and the scope consent; returns the e-mail, or
  /// null when the parent cancels.
  Future<String?> connect() async {
    await _init();
    try {
      final account = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
      await GoogleSignIn.instance.authorizationClient.authorizeScopes(scopes);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_emailKey, account.email);
      return account.email;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw const DriveAuthException();
    }
  }

  /// An HTTP client adding the Drive authorization headers; throws
  /// [DriveAuthException] when the token cannot be had without a prompt.
  Future<http.Client> client() async {
    await _init();
    final headers = await GoogleSignIn.instance.authorizationClient
        .authorizationHeaders(scopes, promptIfNecessary: false);
    if (headers == null) throw const DriveAuthException();
    return _AuthClient(headers);
  }

  Future<void> disconnect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_emailKey);
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}

class _AuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _AuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request..headers.addAll(_headers));

  @override
  void close() => _inner.close();
}
