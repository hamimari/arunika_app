import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/data/repositories/auth_repository.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/account_security/account_security_screen.dart';
import 'package:arunika_app/presentation/screens/account_security/login_methods_cubit.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/presentation/screens/signin/signin_bloc.dart';
import 'package:arunika_app/presentation/screens/signin/signin_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_google.dart';

class _MockGoogleRepo extends Mock implements GoogleAuthRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockUserRepo extends Mock implements UserRepository {}

class _MockAuthNotifier extends Mock implements AuthNotifier {}

const _session = AuthSession(accessToken: 'a', refreshToken: 'r', userId: 'u1');

void main() {
  late _MockGoogleRepo googleRepo;
  late FakeGoogleIdTokenProvider google;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    googleRepo = _MockGoogleRepo();
    google = FakeGoogleIdTokenProvider();
    if (locator.isRegistered<AuthNotifier>()) {
      locator.unregister<AuthNotifier>();
    }
    final auth = _MockAuthNotifier();
    when(() => auth.checkAuth()).thenAnswer((_) async {});
    locator.registerSingleton<AuthNotifier>(auth);
  });

  tearDown(() {
    unregisterGoogleTestDeps();
    if (locator.isRegistered<GoogleSignInCubit>()) {
      locator.unregister<GoogleSignInCubit>();
    }
    if (locator.isRegistered<AuthNotifier>()) {
      locator.unregister<AuthNotifier>();
    }
  });

  Future<void> registerGoogle({required bool on}) async {
    await registerGoogleTestDeps(googleLogin: on, google: google);
    locator.registerFactory(
      () => GoogleSignInCubit(
        google: google,
        repository: googleRepo,
        startSession: (_) async {},
      ),
    );
  }

  Widget signInApp() => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/signin',
      routes: [
        GoRoute(
          path: '/signin',
          builder: (_, __) => BlocProvider(
            create: (_) => SigninBloc(
              repository: _MockAuthRepo(),
              userRepository: _MockUserRepo(),
            ),
            child: const SignInScreen(),
          ),
        ),
        GoRoute(
          path: '/shell',
          builder: (_, __) => const Scaffold(body: Text('Shell')),
        ),
      ],
    ),
  );

  group('Masuk', () {
    testWidgets('no Google button while google_login is off', (tester) async {
      await registerGoogle(on: false);
      await tester.pumpWidget(signInApp());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('google_sign_in_button')), findsNothing);
      expect(find.text('atau masuk dengan email'), findsNothing);
    });

    testWidgets('no Google button when the build has no client ID', (
      tester,
    ) async {
      google.configured = false;
      await registerGoogle(on: true);
      await tester.pumpWidget(signInApp());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('google_sign_in_button')), findsNothing);
    });

    testWidgets('a linked Google account lands on Beranda (R2.2)', (
      tester,
    ) async {
      await registerGoogle(on: true);
      when(
        () => googleRepo.signIn(any()),
      ).thenAnswer((_) async => const GoogleSignedIn(_session));
      await tester.pumpWidget(signInApp());
      await tester.pumpAndSettle();

      expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
      expect(find.text('atau masuk dengan email'), findsOneWidget);
      await tester.tap(find.byKey(const Key('google_sign_in_button')));
      await tester.pumpAndSettle();

      expect(find.text('Shell'), findsOneWidget);
    });

    testWidgets('cancelling the picker stays on Masuk quietly (R1.3)', (
      tester,
    ) async {
      google.token = null;
      await registerGoogle(on: true);
      await tester.pumpWidget(signInApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('google_sign_in_button')));
      await tester.pumpAndSettle();

      expect(find.text('Shell'), findsNothing);
      expect(find.text('Oops!'), findsNothing);
      expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    });
  });

  group('Keamanan akun', () {
    Widget securityApp(List<LoginMethod> methods) {
      when(() => googleRepo.loginMethods()).thenAnswer((_) async => methods);
      return MaterialApp(
        home: BlocProvider(
          create: (_) =>
              LoginMethodsCubit(repository: googleRepo, google: google)..load(),
          child: AccountSecurityScreen(canLinkGoogle: () => true),
        ),
      );
    }

    testWidgets('a Google-only user can create a password but not unlink', (
      tester,
    ) async {
      await tester.pumpWidget(
        securityApp(const [
          LoginMethod(
            provider: LoginProvider.google,
            email: 'r@gmail.com',
            removable: false,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Buat password'), findsOneWidget);
      final lepas = tester.widget<TextButton>(
        find.byKey(const Key('google_action')),
      );
      expect(lepas.onPressed, isNull);
      expect(find.textContaining('satu-satunya cara masuk'), findsOneWidget);
    });

    testWidgets('an email-only user can connect Google (R6.2)', (
      tester,
    ) async {
      when(() => googleRepo.linkGoogle(any())).thenAnswer((_) async {});
      await tester.pumpWidget(
        securityApp(const [
          LoginMethod(
            provider: LoginProvider.password,
            email: 'r@example.com',
            removable: false,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ubah'), findsOneWidget);
      await tester.tap(find.text('Hubungkan'));
      await tester.pumpAndSettle();

      verify(() => googleRepo.linkGoogle('google-id-token')).called(1);
      expect(find.text('Akun Google terhubung'), findsOneWidget);
    });

    testWidgets('a Google account owned by someone else is explained', (
      tester,
    ) async {
      when(() => googleRepo.linkGoogle(any())).thenThrow(
        const AuthApiException(status: 409, code: 'GOOGLE_ACCOUNT_IN_USE'),
      );
      await tester.pumpWidget(
        securityApp(const [
          LoginMethod(
            provider: LoginProvider.password,
            email: 'r@example.com',
            removable: false,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hubungkan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Akun Google ini sudah dipakai akun arunika lain.'),
        findsOneWidget,
      );
    });
  });
}
