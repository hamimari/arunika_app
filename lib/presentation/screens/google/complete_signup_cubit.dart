import 'package:arunika_app/data/models/request/signup_request.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CompleteSignupState {
  final String fullName;
  final String childName;
  final DateTime? childBirthDate;
  final String? childGender;
  final bool termsAccepted;
  final bool parentalAccepted;

  final String? fullNameError;
  final String? childNameError;
  final String? childBirthDateError;
  final String? childGenderError;

  final bool isSubmitting;
  final bool isSuccess;

  /// The sign-up ticket ran out or was spent: sign in with Google again.
  final bool expired;
  final String? error;

  const CompleteSignupState({
    this.fullName = '',
    this.childName = '',
    this.childBirthDate,
    this.childGender,
    this.termsAccepted = false,
    this.parentalAccepted = false,
    this.fullNameError,
    this.childNameError,
    this.childBirthDateError,
    this.childGenderError,
    this.isSubmitting = false,
    this.isSuccess = false,
    this.expired = false,
    this.error,
  });

  /// PRD R3.4: the CTA stays disabled until consent is given.
  bool get consentGiven => termsAccepted && parentalAccepted;

  CompleteSignupState copyWith({
    String? fullName,
    String? childName,
    DateTime? childBirthDate,
    String? childGender,
    bool? termsAccepted,
    bool? parentalAccepted,
    String? fullNameError,
    String? childNameError,
    String? childBirthDateError,
    String? childGenderError,
    bool? isSubmitting,
    bool? isSuccess,
    bool? expired,
    String? error,
  }) => CompleteSignupState(
    fullName: fullName ?? this.fullName,
    childName: childName ?? this.childName,
    childBirthDate: childBirthDate ?? this.childBirthDate,
    childGender: childGender ?? this.childGender,
    termsAccepted: termsAccepted ?? this.termsAccepted,
    parentalAccepted: parentalAccepted ?? this.parentalAccepted,
    fullNameError: fullNameError,
    childNameError: childNameError,
    childBirthDateError: childBirthDateError,
    childGenderError: childGenderError,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    isSuccess: isSuccess ?? this.isSuccess,
    expired: expired ?? this.expired,
    error: error,
  );
}

const signupExpiredMessage =
    'Waktu pendaftaran sudah habis. Silakan lanjutkan dengan Google lagi.';

/// Lengkapi profil (PRD R3): nothing is saved until "Mulai pakai arunika",
/// which creates the parent, the Google link, the consents and the first
/// child in one request.
class CompleteSignupCubit extends Cubit<CompleteSignupState> {
  final GoogleNeedsProfile profile;
  final GoogleAuthRepository repository;
  final Future<void> Function(AuthSession) startSession;
  final DateTime Function() now;

  CompleteSignupCubit({
    required this.profile,
    required this.repository,
    required this.startSession,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now,
       super(CompleteSignupState(fullName: profile.name));

  void fullNameChanged(String v) => emit(state.copyWith(fullName: v));
  void childNameChanged(String v) => emit(state.copyWith(childName: v));
  void childBirthDateChanged(DateTime v) =>
      emit(state.copyWith(childBirthDate: v));
  void childGenderChanged(String v) => emit(state.copyWith(childGender: v));
  void termsToggled(bool v) => emit(state.copyWith(termsAccepted: v));
  void parentalToggled(bool v) => emit(state.copyWith(parentalAccepted: v));

  Future<void> submit() async {
    if (!state.consentGiven || state.isSubmitting) return;

    final fullNameError = state.fullName.trim().isEmpty
        ? 'Nama tidak boleh kosong'
        : null;
    final childNameError = state.childName.trim().isEmpty
        ? 'Nama anak wajib diisi'
        : null;
    final birthError = state.childBirthDate == null
        ? 'Tanggal lahir wajib diisi'
        : null;
    final genderError = state.childGender == null
        ? 'Jenis kelamin wajib diisi'
        : null;
    if ([fullNameError, childNameError, birthError, genderError]
        .any((e) => e != null)) {
      emit(
        state.copyWith(
          fullNameError: fullNameError,
          childNameError: childNameError,
          childBirthDateError: birthError,
          childGenderError: genderError,
        ),
      );
      return;
    }

    if (!now().isBefore(profile.expiresAt)) {
      emit(state.copyWith(expired: true, error: signupExpiredMessage));
      return;
    }

    emit(state.copyWith(isSubmitting: true));
    try {
      final session = await repository.completeSignup(
        signupTicket: profile.signupTicket,
        fullName: state.fullName.trim(),
        child: ChildRequest(
          name: state.childName.trim(),
          gender: state.childGender!,
          dateOfBirth: state.childBirthDate!.toIso8601String(),
        ),
      );
      await startSession(session);
      // Starting the session navigates away and may already have closed us.
      if (isClosed) return;
      emit(state.copyWith(isSubmitting: false, isSuccess: true));
    } on AuthApiException catch (e) {
      if (isClosed) return;
      switch (e.code) {
        case 'TICKET_INVALID':
        case 'TICKET_USED':
          emit(
            state.copyWith(
              isSubmitting: false,
              expired: true,
              error: signupExpiredMessage,
            ),
          );
        case 'ACCOUNT_EXISTS':
        case 'GOOGLE_ACCOUNT_IN_USE':
          emit(
            state.copyWith(
              isSubmitting: false,
              expired: true,
              error:
                  'Akun Google ini sudah terdaftar. Silakan masuk dengan Google.',
            ),
          );
        default:
          emit(
            state.copyWith(
              isSubmitting: false,
              error: e.isNetwork
                  ? 'Koneksi terputus. Periksa internet kamu lalu coba lagi.'
                  : 'Sedang terjadi kesalahan, silakan coba beberapa saat lagi',
            ),
          );
      }
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isSubmitting: false,
          error: 'Sedang terjadi kesalahan, silakan coba beberapa saat lagi',
        ),
      );
    }
  }
}
