import 'package:arunika_app/data/models/request/signup_request.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/google/complete_signup_cubit.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_google.dart';

class _MockRepo extends Mock implements GoogleAuthRepository {}

const _session = AuthSession(
  accessToken: 'a',
  refreshToken: 'r',
  userId: 'u1',
  linked: true,
);

void main() {
  late _MockRepo repo;
  late FakeGoogleIdTokenProvider google;
  late List<AuthSession> started;

  setUp(() {
    repo = _MockRepo();
    google = FakeGoogleIdTokenProvider();
    started = [];
  });

  GoogleSignInCubit cubit() => GoogleSignInCubit(
    google: google,
    repository: repo,
    startSession: (s) async => started.add(s),
  );

  group('GoogleSignInCubit', () {
    test('a known account starts the session', () async {
      when(() => repo.signIn('google-id-token'))
          .thenAnswer((_) async => const GoogleSignedIn(_session));
      final c = cubit();

      await c.signIn();

      expect(c.state.status, GoogleSignInStatus.signedIn);
      expect(started.single.linked, isTrue);
    });

    test('closing the account picker is not an error (R1.3)', () async {
      google.token = null;
      final c = cubit();

      await c.signIn();

      expect(c.state.status, GoogleSignInStatus.idle);
      expect(c.state.error, isNull);
      verifyNever(() => repo.signIn(any()));
    });

    test('a Google failure shows the R1.3 message', () async {
      google.error = const GoogleSignInFailed('network');
      final c = cubit();

      await c.signIn();

      expect(c.state.status, GoogleSignInStatus.failed);
      expect(c.state.error, googleSignInFailedMessage);
    });

    test('diagnostics shows the Google error code under the message', () async {
      google.error = const GoogleSignInFailed('canceled: [16] reauth');
      final c = GoogleSignInCubit(
        google: google,
        repository: repo,
        startSession: (s) async => started.add(s),
        showDiagnostics: true,
      );

      await c.signIn();

      expect(
        c.state.error,
        '$googleSignInFailedMessage\n\nKode: canceled: [16] reauth',
      );
    });

    test('diagnostics shows the backend status and code', () async {
      when(() => repo.signIn('google-id-token')).thenThrow(
        const AuthApiException(status: 401, code: 'INVALID_GOOGLE_TOKEN'),
      );
      final c = GoogleSignInCubit(
        google: google,
        repository: repo,
        startSession: (s) async => started.add(s),
        showDiagnostics: true,
      );

      await c.signIn();

      expect(c.state.error, endsWith('Kode: backend 401 INVALID_GOOGLE_TOKEN'));
    });

    test('a new user goes to Lengkapi profil without a session', () async {
      final profile = GoogleNeedsProfile(
        signupTicket: 't',
        name: 'Rahma',
        email: 'r@gmail.com',
        expiresAt: DateTime(2030),
      );
      when(() => repo.signIn(any())).thenAnswer((_) async => profile);
      final c = cubit();

      await c.signIn();

      expect(c.state.status, GoogleSignInStatus.needsProfile);
      expect(c.state.profile, same(profile));
      expect(started, isEmpty);
    });

    test('the flag being off is explained', () async {
      when(() => repo.signIn(any())).thenThrow(
        const AuthApiException(status: 403, code: 'FEATURE_DISABLED'),
      );
      final c = cubit();

      await c.signIn();

      expect(c.state.error, contains('belum tersedia'));
    });

    test('linking with the right password signs in (R2.4)', () async {
      when(() => repo.signIn(any())).thenAnswer(
        (_) async =>
            const GoogleNeedsPassword(linkTicket: 'l', emailMasked: 'b•••'),
      );
      when(() => repo.linkWithPassword('l', 'rahasia'))
          .thenAnswer((_) async => _session);
      final c = cubit();

      await c.signIn();
      expect(c.state.status, GoogleSignInStatus.needsPassword);
      await c.linkWithPassword('rahasia');

      expect(c.state.status, GoogleSignInStatus.signedIn);
      expect(started, hasLength(1));
    });

    test('a wrong password keeps the sheet open with an error', () async {
      when(() => repo.signIn(any())).thenAnswer(
        (_) async =>
            const GoogleNeedsPassword(linkTicket: 'l', emailMasked: 'b•••'),
      );
      when(() => repo.linkWithPassword(any(), any())).thenThrow(
        const AuthApiException(status: 401, code: 'INVALID_CREDENTIAL'),
      );
      final c = cubit();

      await c.signIn();
      await c.linkWithPassword('salah');

      expect(c.state.status, GoogleSignInStatus.needsPassword);
      expect(c.state.linkError, 'Kata sandi salah');
      expect(started, isEmpty);
    });
  });

  group('CompleteSignupCubit', () {
    final profile = GoogleNeedsProfile(
      signupTicket: 'ticket',
      name: 'Rahma',
      email: 'r@gmail.com',
      expiresAt: DateTime(2026, 12, 3, 10, 15),
    );
    var now = DateTime(2026, 12, 3, 10);

    setUpAll(() {
      registerFallbackValue(
        ChildRequest(name: '', gender: '', dateOfBirth: ''),
      );
    });

    CompleteSignupCubit filled() {
      final c = CompleteSignupCubit(
        profile: profile,
        repository: repo,
        startSession: (s) async => started.add(s),
        now: () => now,
      )
        ..childNameChanged('Hamiz')
        ..childBirthDateChanged(DateTime(2022, 1, 1))
        ..childGenderChanged('Laki-Laki');
      return c;
    }

    setUp(() => now = DateTime(2026, 12, 3, 10));

    test('the name is pre-filled from Google (R3.2)', () {
      expect(filled().state.fullName, 'Rahma');
    });

    test('nothing is sent until consent is given (R3.4)', () async {
      final c = filled();

      await c.submit();

      verifyNever(
        () => repo.completeSignup(
          signupTicket: any(named: 'signupTicket'),
          fullName: any(named: 'fullName'),
          child: any(named: 'child'),
        ),
      );
      expect(c.state.isSubmitting, isFalse);
    });

    test('creates the account and starts the session (R3.5)', () async {
      when(
        () => repo.completeSignup(
          signupTicket: 'ticket',
          fullName: 'Rahma',
          child: any(named: 'child'),
        ),
      ).thenAnswer((_) async => _session);
      final c = filled()
        ..termsToggled(true)
        ..parentalToggled(true);

      await c.submit();

      expect(c.state.isSuccess, isTrue);
      expect(started, hasLength(1));
    });

    test('an expired ticket sends the parent back (R3.6)', () async {
      now = DateTime(2026, 12, 3, 10, 16);
      final c = filled()
        ..termsToggled(true)
        ..parentalToggled(true);

      await c.submit();

      expect(c.state.expired, isTrue);
      expect(c.state.error, signupExpiredMessage);
      verifyNever(
        () => repo.completeSignup(
          signupTicket: any(named: 'signupTicket'),
          fullName: any(named: 'fullName'),
          child: any(named: 'child'),
        ),
      );
    });

    test('a spent ticket from the server is treated as expired', () async {
      when(
        () => repo.completeSignup(
          signupTicket: any(named: 'signupTicket'),
          fullName: any(named: 'fullName'),
          child: any(named: 'child'),
        ),
      ).thenThrow(const AuthApiException(status: 409, code: 'TICKET_USED'));
      final c = filled()
        ..termsToggled(true)
        ..parentalToggled(true);

      await c.submit();

      expect(c.state.expired, isTrue);
    });

    test('missing child details are flagged', () async {
      final c = CompleteSignupCubit(
        profile: profile,
        repository: repo,
        startSession: (s) async {},
        now: () => now,
      )
        ..termsToggled(true)
        ..parentalToggled(true);

      await c.submit();

      expect(c.state.childNameError, isNotNull);
      expect(c.state.childBirthDateError, isNotNull);
      expect(c.state.childGenderError, isNotNull);
    });
  });
}
