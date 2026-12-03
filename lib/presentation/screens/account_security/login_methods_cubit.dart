import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LoginMethodsState {
  final List<LoginMethod> methods;
  final bool isLoading;
  final bool isBusy;
  final String? error;

  /// One-off confirmation for a snackbar.
  final String? message;

  const LoginMethodsState({
    this.methods = const [],
    this.isLoading = true,
    this.isBusy = false,
    this.error,
    this.message,
  });

  LoginMethod? method(LoginProvider p) {
    for (final m in methods) {
      if (m.provider == p) return m;
    }
    return null;
  }

  bool get hasPassword => method(LoginProvider.password) != null;
  bool get hasGoogle => method(LoginProvider.google) != null;

  LoginMethodsState copyWith({
    List<LoginMethod>? methods,
    bool? isLoading,
    bool? isBusy,
    String? error,
    String? message,
  }) => LoginMethodsState(
    methods: methods ?? this.methods,
    isLoading: isLoading ?? this.isLoading,
    isBusy: isBusy ?? this.isBusy,
    error: error,
    message: message,
  );
}

/// Copy for a refused sign-in-method change, by backend code.
String loginMethodsErrorMessage(Object error) {
  if (error is GoogleSignInFailed) {
    return 'Masuk dengan Google belum berhasil. Coba lagi.';
  }
  if (error is AuthApiException) {
    switch (error.code) {
      case 'GOOGLE_ACCOUNT_IN_USE':
        return 'Akun Google ini sudah dipakai akun arunika lain.';
      case 'GOOGLE_EMAIL_IN_USE':
        return 'Email akun Google ini sudah dipakai akun arunika lain.';
      case 'GOOGLE_ALREADY_LINKED':
        return 'Akun kamu sudah terhubung dengan Google.';
      case 'LAST_LOGIN_METHOD':
        return 'Ini satu-satunya cara masuk ke akunmu, jadi tidak bisa dilepas.';
      case 'REAUTH_REQUIRED':
        return 'Konfirmasi sudah kedaluwarsa. Silakan coba lagi.';
      case 'INVALID_CREDENTIAL':
        return 'Kata sandi salah';
      case 'GOOGLE_TOKEN_INVALID':
        return 'Pilih akun Google yang terhubung dengan arunika.';
      case 'LOCKED':
        return 'Terlalu banyak percobaan. Coba lagi dalam 15 menit.';
      case 'FEATURE_DISABLED':
        return 'Masuk dengan Google belum tersedia.';
      case 'INVALID_INPUT':
        return error.message.contains('8')
            ? 'Kata sandi minimal 8 karakter'
            : 'Data belum sesuai. Periksa lagi.';
    }
    if (error.isNetwork) {
      return 'Koneksi terputus. Periksa internet kamu lalu coba lagi.';
    }
  }
  return 'Sedang terjadi kesalahan, silakan coba beberapa saat lagi';
}

/// Profil › Keamanan akun (PRD R6).
class LoginMethodsCubit extends Cubit<LoginMethodsState> {
  final GoogleAuthRepository repository;
  final GoogleIdTokenProvider google;

  LoginMethodsCubit({required this.repository, required this.google})
    : super(const LoginMethodsState());

  Future<void> load() async {
    emit(state.copyWith(isLoading: true));
    try {
      final methods = await repository.loginMethods();
      emit(state.copyWith(methods: methods, isLoading: false));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: loginMethodsErrorMessage(e)));
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    if (state.isBusy) return;
    emit(state.copyWith(isBusy: true));
    try {
      await action();
      final methods = await repository.loginMethods();
      emit(state.copyWith(methods: methods, isBusy: false, message: done));
    } catch (e) {
      emit(state.copyWith(isBusy: false, error: loginMethodsErrorMessage(e)));
    }
  }

  /// R6.2 "Hubungkan".
  Future<void> linkGoogle() async {
    if (state.isBusy) return;
    final String? idToken;
    try {
      idToken = await google.signIn();
    } catch (e) {
      emit(state.copyWith(error: loginMethodsErrorMessage(e)));
      return;
    }
    if (idToken == null) return;
    await _run(
      () => repository.linkGoogle(idToken!),
      'Akun Google terhubung',
    );
  }

  /// R6.4: needs a fresh re-auth token.
  Future<void> unlink(LoginProvider provider, String reauthToken) => _run(
    () => repository.unlink(provider, reauthToken),
    provider == LoginProvider.google
        ? 'Tautan Google dilepas'
        : 'Kata sandi dihapus',
  );

  /// R6.3 "Buat password", or "Ubah" with a re-auth token.
  Future<void> setPassword(String newPassword, {String? reauthToken}) {
    final creating = !state.hasPassword;
    return _run(
      () => repository.setPassword(newPassword, reauthToken: reauthToken),
      creating ? 'Kata sandi dibuat' : 'Kata sandi diubah',
    );
  }
}
