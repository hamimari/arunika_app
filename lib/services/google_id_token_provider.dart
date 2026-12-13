import 'package:arunika_app/config/app_config.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thrown when Google sign-in fails for a reason other than the parent
/// closing the account picker (network, Play services, misconfiguration).
class GoogleSignInFailed implements Exception {
  final String message;
  const GoogleSignInFailed(this.message);

  @override
  String toString() => 'GoogleSignInFailed: $message';
}

/// Diagnostic builds only: shows why Google sign-in failed, for phones whose
/// logs can't be read. Off unless built with
/// `--dart-define=GOOGLE_SIGN_IN_DIAGNOSTICS=true`.
const googleSignInDiagnostics = bool.fromEnvironment(
  'GOOGLE_SIGN_IN_DIAGNOSTICS',
);

/// The failure to report for [e], or null when it counts as the parent closing
/// the picker. Credential Manager also reports some setup errors as
/// `canceled`, so [diagnostics] reports those too.
GoogleSignInFailed? googleSignInFailureFor(
  GoogleSignInException e, {
  required bool diagnostics,
}) {
  final silent =
      e.code == GoogleSignInExceptionCode.canceled ||
      e.code == GoogleSignInExceptionCode.interrupted;
  if (silent && !diagnostics) return null;
  return GoogleSignInFailed('${e.code.name}: ${e.description}');
}

/// Gets a Google ID token for the backend. Only the token leaves this class;
/// it is sent once and never stored (PRD R8.1).
abstract class GoogleIdTokenProvider {
  /// False when the build has no server client ID, so Google buttons hide.
  bool get isConfigured;

  /// Shows the account picker. Returns the ID token, or null when the parent
  /// cancels. Throws [GoogleSignInFailed] on any other failure.
  Future<String?> signIn();

  /// Signs the app out of Google so the picker shows again (PRD R8.2).
  Future<void> signOut();
}

/// [GoogleIdTokenProvider] backed by `google_sign_in` 7.x (Credential
/// Manager on Android). Scopes stay at the defaults: openid, email, profile.
class PluginGoogleIdTokenProvider implements GoogleIdTokenProvider {
  final String serverClientId;
  Future<void>? _initialized;

  PluginGoogleIdTokenProvider({String? serverClientId})
    : serverClientId = serverClientId ?? AppConfig.googleServerClientId;

  @override
  bool get isConfigured => serverClientId.isNotEmpty;

  Future<void> _init() => _initialized ??= GoogleSignIn.instance.initialize(
    serverClientId: serverClientId,
  );

  @override
  Future<String?> signIn() async {
    if (!isConfigured) {
      throw const GoogleSignInFailed('GOOGLE_SERVER_CLIENT_ID is not set');
    }
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const GoogleSignInFailed('Google returned no ID token');
      }
      return token;
    } on GoogleSignInException catch (e) {
      final failure = googleSignInFailureFor(
        e,
        diagnostics: googleSignInDiagnostics,
      );
      if (failure == null) return null;
      throw failure;
    }
  }

  @override
  Future<void> signOut() async {
    if (!isConfigured || _initialized == null) return;
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Best effort: the arunika session is already gone.
    }
  }
}
