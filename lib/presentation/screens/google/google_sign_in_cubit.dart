import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum GoogleSignInStatus {
  idle,
  connecting,
  signedIn,
  needsProfile,
  needsPassword,
  failed,
}

class GoogleSignInState {
  final GoogleSignInStatus status;
  final GoogleNeedsProfile? profile;
  final GoogleNeedsPassword? link;
  final String? error;

  /// Link-with-password dialog (PRD R2.4).
  final bool isLinking;
  final String? linkError;

  const GoogleSignInState({
    this.status = GoogleSignInStatus.idle,
    this.profile,
    this.link,
    this.error,
    this.isLinking = false,
    this.linkError,
  });

  bool get isConnecting => status == GoogleSignInStatus.connecting;
}

const googleSignInFailedMessage =
    'Masuk dengan Google belum berhasil. Coba lagi, atau masuk dengan email.';

/// Copy for a refused Google sign-in, by backend code.
String googleErrorMessage(Object error) {
  if (error is AuthApiException) {
    switch (error.code) {
      case 'FEATURE_DISABLED':
        return 'Masuk dengan Google belum tersedia. Silakan masuk dengan email.';
      case 'GOOGLE_EMAIL_UNVERIFIED':
        return 'Email akun Google ini belum diverifikasi Google. Pilih akun lain atau masuk dengan email.';
      case 'LOCKED':
        return 'Terlalu banyak percobaan. Coba lagi dalam 15 menit.';
    }
    if (error.status == 429) {
      return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
    }
  }
  return googleSignInFailedMessage;
}

/// Short technical cause, shown only in diagnostic builds.
String _diagnosticCode(Object error) => switch (error) {
  GoogleSignInFailed(:final message) => message,
  AuthApiException(:final status, :final code) => 'backend $status $code',
  _ => '$error',
};

/// "Lanjutkan dengan Google": gets a Google ID token, asks the backend what
/// to do with it, and starts the session when the account is known.
class GoogleSignInCubit extends Cubit<GoogleSignInState> {
  final GoogleIdTokenProvider google;
  final GoogleAuthRepository repository;
  final Future<void> Function(AuthSession) startSession;

  /// Appends the technical cause to the error message.
  final bool showDiagnostics;

  GoogleSignInCubit({
    required this.google,
    required this.repository,
    required this.startSession,
    this.showDiagnostics = googleSignInDiagnostics,
  }) : super(const GoogleSignInState());

  Future<void> signIn() async {
    if (state.isConnecting) return; // R1.2: no double tap.
    emit(const GoogleSignInState(status: GoogleSignInStatus.connecting));
    try {
      final idToken = await google.signIn();
      if (idToken == null) {
        // R1.3: closing the picker is not an error.
        emit(const GoogleSignInState());
        return;
      }
      final outcome = await repository.signIn(idToken);
      switch (outcome) {
        case GoogleSignedIn(:final session):
          await startSession(session);
          if (isClosed) return; // the session start may have navigated away
          emit(const GoogleSignInState(status: GoogleSignInStatus.signedIn));
        case GoogleNeedsProfile():
          emit(
            GoogleSignInState(
              status: GoogleSignInStatus.needsProfile,
              profile: outcome,
            ),
          );
        case GoogleNeedsPassword():
          emit(
            GoogleSignInState(
              status: GoogleSignInStatus.needsPassword,
              link: outcome,
            ),
          );
      }
    } catch (e) {
      final message = googleErrorMessage(e);
      emit(
        GoogleSignInState(
          status: GoogleSignInStatus.failed,
          error: showDiagnostics
              ? '$message\n\nKode: ${_diagnosticCode(e)}'
              : message,
        ),
      );
    }
  }

  /// Confirms the matching email account's password to link Google.
  Future<void> linkWithPassword(String password) async {
    final link = state.link;
    if (link == null || state.isLinking) return;
    if (password.isEmpty) {
      emit(_linkState(link, error: 'Kata sandi tidak boleh kosong'));
      return;
    }
    emit(_linkState(link, linking: true));
    try {
      final session = await repository.linkWithPassword(
        link.linkTicket,
        password,
      );
      await startSession(session);
      if (isClosed) return;
      emit(const GoogleSignInState(status: GoogleSignInStatus.signedIn));
    } on AuthApiException catch (e) {
      if (e.code == 'TICKET_INVALID' || e.code == 'TICKET_USED') {
        emit(
          const GoogleSignInState(
            status: GoogleSignInStatus.failed,
            error: 'Waktu menautkan sudah habis. Silakan masuk dengan Google lagi.',
          ),
        );
        return;
      }
      emit(
        _linkState(
          link,
          error: e.code == 'INVALID_CREDENTIAL'
              ? 'Kata sandi salah'
              : googleErrorMessage(e),
        ),
      );
    } catch (e) {
      emit(_linkState(link, error: googleErrorMessage(e)));
    }
  }

  void dismiss() => emit(const GoogleSignInState());

  GoogleSignInState _linkState(
    GoogleNeedsPassword link, {
    bool linking = false,
    String? error,
  }) => GoogleSignInState(
    status: GoogleSignInStatus.needsPassword,
    link: link,
    isLinking: linking,
    linkError: error,
  );
}
