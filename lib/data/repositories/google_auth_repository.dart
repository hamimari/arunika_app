import 'package:arunika_app/data/api/google_auth_api.dart';
import 'package:arunika_app/data/models/request/consent_request.dart';
import 'package:arunika_app/data/models/request/signup_request.dart';
import 'package:dio/dio.dart';

/// A backend refusal with its stable `code` (see backend `auth_errors.go`).
class AuthApiException implements Exception {
  final int? status;
  final String code;
  final String message;

  const AuthApiException({this.status, required this.code, this.message = ''});

  /// No response at all (offline, timeout).
  bool get isNetwork => status == null;

  factory AuthApiException.from(DioException e) {
    final data = e.response?.data;
    final map = data is Map ? data : const {};
    return AuthApiException(
      status: e.response?.statusCode,
      code: map['code'] is String ? map['code'] as String : '',
      message: map['error'] is String ? map['error'] as String : '',
    );
  }

  @override
  String toString() => 'AuthApiException($status, $code, $message)';
}

/// An arunika session (same shape as an email login).
class AuthSession {
  final String accessToken;
  final String refreshToken;
  final String userId;

  /// True when this sign-in just linked Google to an existing account.
  final bool linked;

  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    this.linked = false,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    accessToken: json['access_token'] as String? ?? '',
    refreshToken: json['refresh_token'] as String? ?? '',
    userId: json['user_id'] as String? ?? '',
    linked: json['linked'] as bool? ?? false,
  );
}

/// What `POST /auth/google` decided.
sealed class GoogleSignInOutcome {
  const GoogleSignInOutcome();
}

/// Linked or auto-linked account: signed in.
class GoogleSignedIn extends GoogleSignInOutcome {
  final AuthSession session;
  const GoogleSignedIn(this.session);
}

/// New user: show Lengkapi profil. Nothing is saved yet (PRD R3.6).
class GoogleNeedsProfile extends GoogleSignInOutcome {
  final String signupTicket;
  final String name;
  final String email;
  final DateTime expiresAt;

  const GoogleNeedsProfile({
    required this.signupTicket,
    required this.name,
    required this.email,
    required this.expiresAt,
  });
}

/// An email account with an unproven address matches: confirm its password
/// once to link (PRD R2.4).
class GoogleNeedsPassword extends GoogleSignInOutcome {
  final String linkTicket;
  final String emailMasked;
  const GoogleNeedsPassword({required this.linkTicket, required this.emailMasked});
}

enum LoginProvider { password, google }

class LoginMethod {
  final LoginProvider provider;
  final String email;
  final String linkedVia;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final bool removable;

  const LoginMethod({
    required this.provider,
    required this.email,
    this.linkedVia = '',
    this.createdAt,
    this.lastUsedAt,
    required this.removable,
  });

  static LoginMethod? fromJson(Map<String, dynamic> json) {
    final provider = switch (json['provider']) {
      'password' => LoginProvider.password,
      'google' => LoginProvider.google,
      _ => null,
    };
    if (provider == null) return null;
    return LoginMethod(
      provider: provider,
      email: json['email'] as String? ?? '',
      linkedVia: json['linked_via'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      lastUsedAt: DateTime.tryParse(json['last_used_at'] as String? ?? ''),
      removable: json['removable'] as bool? ?? false,
    );
  }
}

/// Wraps [GoogleAuthApi]; every failure with a response becomes an
/// [AuthApiException] so callers switch on its `code`.
class GoogleAuthRepository {
  final GoogleAuthApi api;
  final DateTime Function() now;

  GoogleAuthRepository(this.api, {DateTime Function()? now})
    : now = now ?? DateTime.now;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on DioException catch (e) {
      throw AuthApiException.from(e);
    }
  }

  Future<GoogleSignInOutcome> signIn(String idToken) async {
    try {
      final json = await api.signIn(idToken);
      if (json['needs_profile'] == true) {
        final prefill = json['prefill'] is Map
            ? json['prefill'] as Map
            : const {};
        final expiresIn = json['expires_in'] as int? ?? 15 * 60;
        return GoogleNeedsProfile(
          signupTicket: json['signup_ticket'] as String? ?? '',
          name: prefill['name'] as String? ?? '',
          email: prefill['email'] as String? ?? '',
          expiresAt: now().add(Duration(seconds: expiresIn)),
        );
      }
      return GoogleSignedIn(AuthSession.fromJson(json));
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 &&
          data is Map &&
          data['code'] == 'NEEDS_PASSWORD_TO_LINK') {
        return GoogleNeedsPassword(
          linkTicket: data['link_ticket'] as String? ?? '',
          emailMasked: data['email'] as String? ?? '',
        );
      }
      throw AuthApiException.from(e);
    }
  }

  Future<AuthSession> completeSignup({
    required String signupTicket,
    required String fullName,
    required ChildRequest child,
    ConsentRequest consent = const ConsentRequest.current(),
  }) => _call(() async {
    final json = await api.completeSignup({
      'signup_ticket': signupTicket,
      'full_name': fullName,
      'child': child.toJson(),
      'consent': consent.toJson(),
    });
    return AuthSession.fromJson(json);
  });

  Future<AuthSession> linkWithPassword(String linkTicket, String password) =>
      _call(() async => AuthSession.fromJson(await api.link(linkTicket, password)));

  /// Returns a re-auth token valid for 5 minutes.
  Future<String> reauth({String? password, String? idToken}) => _call(() async {
    final json = await api.reauth(password: password, idToken: idToken);
    return json['reauth_token'] as String? ?? '';
  });

  Future<List<LoginMethod>> loginMethods() => _call(() async {
    final raw = await api.loginMethods();
    return raw
        .whereType<Map<String, dynamic>>()
        .map(LoginMethod.fromJson)
        .whereType<LoginMethod>()
        .toList();
  });

  Future<void> linkGoogle(String idToken) => _call(() => api.linkGoogle(idToken));

  Future<void> unlink(LoginProvider provider, String reauthToken) =>
      _call(() => api.unlink(provider.name, reauthToken));

  Future<void> setPassword(String newPassword, {String? reauthToken}) =>
      _call(() => api.setPassword(newPassword, reauthToken: reauthToken));
}
