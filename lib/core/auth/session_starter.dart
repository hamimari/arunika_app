import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/core/storage/SecureStorageToken.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Starts an arunika session from a Google sign-in: stores the tokens like
/// email login does, loads the profile, and remembers to show the one-time
/// "Akun Google kamu sudah terhubung" notice when Google was just linked.
class SessionStarter {
  final UserRepository users;
  final AuthNotifier auth;

  const SessionStarter({required this.users, required this.auth});

  Future<void> start(AuthSession session) async {
    await SecureTokenStorage.saveToken(session.accessToken);
    await SecureTokenStorage.saveRefreshToken(session.refreshToken);
    if (session.userId.isNotEmpty) {
      await SecureTokenStorage.saveUserId(session.userId);
    }
    await auth.checkAuth();
    if (session.linked) await LinkedNotice.markPending();
    try {
      final profile = await users.findById(session.userId);
      await LocalProfileStorage.save(profile);
    } catch (_) {
      // The session is valid; screens load the profile again on their own.
    }
  }
}

/// The one-time notice shown on Beranda after Google is linked (PRD R2.3).
class LinkedNotice {
  static const _key = 'google_linked_notice_pending';

  static Future<void> markPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  /// True once: reading it clears it.
  static Future<bool> consume() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getBool(_key) ?? false;
    if (pending) await prefs.remove(_key);
    return pending;
  }
}
