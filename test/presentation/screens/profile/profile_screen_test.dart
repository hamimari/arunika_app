import '../../../helpers/fake_google.dart';
import 'dart:async';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/data/models/request/update_user_request.dart';
import 'package:arunika_app/data/models/response/child_response.dart';
import 'package:arunika_app/data/models/response/subscription_info.dart';
import 'package:arunika_app/data/models/response/user_response.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/profile/profile_bloc.dart';
import 'package:arunika_app/presentation/screens/profile/profile_event.dart';
import 'package:arunika_app/presentation/screens/profile/profile_screen.dart';
import 'package:arunika_app/presentation/screens/profile/profile_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockUserRepository extends Mock implements UserRepository {}

class _StubAuthNotifier extends Mock implements AuthNotifier {
  bool loggedOut = false;

  @override
  Future<void> logout() async {
    loggedOut = true;
  }
}

UserResponse _user() => UserResponse(
  id: 'u1',
  name: 'Budi',
  phoneNumber: '081234',
  emailAddress: 'budi@example.test',
  address: 'Jl. Test',
  city: 'Jakarta',
  children: [
    ChildResponse(
      id: 'c1',
      name: 'Ani',
      // The edit form's dropdown (child_form.dart) only has items for these
      // two exact Indonesian strings — anything else, including the 'M'/'F'
      // used elsewhere in this test suite's own fixtures, throws a dropdown
      // assertion the moment the sheet opens. Matches what signup and
      // profile-edit themselves actually write.
      gender: 'Perempuan',
      dateOfBirth: '2020-01-01',
    ),
  ],
);

UserResponse _subscribedUser(SubscriptionInfo subscription) {
  final u = _user();
  return UserResponse(
    id: u.id,
    name: u.name,
    phoneNumber: u.phoneNumber,
    emailAddress: u.emailAddress,
    address: u.address,
    city: u.city,
    children: u.children,
    isSubscribed: true,
    subscription: subscription,
  );
}

/// `ProfileScreen` degrades gracefully by design: it has no separate loading
/// state, just placeholder text ('-') until `ProfileBloc` resolves a user
/// (from cache or the network) or gives up — the bloc's own `ProfileInitial`
/// handler swallows a failed fetch and leaves `user` null rather than
/// surfacing an error. These tests pin exactly that graceful-degrade
/// behaviour, plus the two real actions this screen offers: opening the edit
/// sheet, and logging out.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(
      UpdateUserRequest(
        id: '',
        name: '',
        phoneNumber: '',
        emailAddress: '',
        address: '',
        city: '',
        child: [],
      ),
    );
  });

  late _MockUserRepository repo;
  late _StubAuthNotifier auth;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'user_id': 'u1'});
    SharedPreferences.setMockInitialValues({});
    repo = _MockUserRepository();
    auth = _StubAuthNotifier();
    if (locator.isRegistered<AuthNotifier>()) {
      locator.unregister<AuthNotifier>();
    }
    locator.registerSingleton<AuthNotifier>(auth);
    await registerGoogleTestDeps();
  });

  tearDown(() {
    unregisterGoogleTestDeps();
    if (locator.isRegistered<AuthNotifier>()) {
      locator.unregister<AuthNotifier>();
    }
  });

  Future<void> pumpProfile(WidgetTester tester) async {
    // The header alone nearly fills the default 800x600 test surface,
    // leaving the ListView below it almost no height — at zero extent a
    // sliver viewport does not build off-screen children at all, so "Keluar"
    // (inside that list) is simply absent from the tree, not just off-screen.
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (_, __) => BlocProvider(
            create: (_) => ProfileBloc(repository: repo)..add(ProfileInitial()),
            child: const ProfileScreen(),
          ),
        ),
        GoRoute(
          path: '/premium',
          builder: (_, state) => Text('premium-${state.extra}'),
        ),
        GoRoute(
          path: '/payment-history',
          builder: (_, __) => const Text('payment-history'),
        ),
        // logout navigates here — registered so context.go('/landing')
        // resolves instead of throwing on an unknown route.
        GoRoute(path: '/landing', builder: (_, __) => const SizedBox.shrink()),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  void ignoreOverflow(WidgetTester tester) {
    // child_form.dart's phone field hardcodes a 70px "+62" prefix box sized
    // for the real Poppins font; under test's fallback font it overflows by
    // a few pixels. Not what these tests are about.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('RenderFlex overflowed')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);
  }

  testWidgets(
    'should_show_a_placeholder_rather_than_crash_when_the_profile_fetch_fails',
    (tester) async {
      when(() => repo.findById(any())).thenThrow(Exception('network down'));

      await pumpProfile(tester);

      // The bloc's ProfileInitial handler swallows the failure and leaves
      // `user` null; the screen must render its placeholder state, not throw.
      expect(find.text('-'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('should_show_the_child_name_once_the_profile_loads', (
    tester,
  ) async {
    when(() => repo.findById(any())).thenAnswer((_) async => _user());

    await pumpProfile(tester);

    expect(find.text('Ani'), findsOneWidget);
  });

  testWidgets('should_open_the_edit_sheet_for_the_loaded_child', (
    tester,
  ) async {
    when(() => repo.findById(any())).thenAnswer((_) async => _user());

    // child_form.dart's phone field hardcodes a 70px "+62" prefix box sized
    // for the real Poppins font; the test environment's fallback font
    // renders that text a few pixels wider, overflowing by ~3px on a device
    // that never actually shows this. Not something these tests are about —
    // silencing it here rather than changing production layout to satisfy a
    // font substitution that only exists under test.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('RenderFlex overflowed')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    await pumpProfile(tester);
    await tester.tap(find.byKey(const ValueKey('edit-profile')));
    await tester.pumpAndSettle();

    // A bottom sheet opened rather than nothing happening (the handler
    // returns early with no child loaded — this proves it did not).
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('should_not_open_an_edit_sheet_before_any_child_has_loaded', (
    tester,
  ) async {
    // A Completer rather than Future.delayed: this test's whole point is
    // to sit in the not-yet-loaded state deliberately, and a real timer
    // left pending when the tree is disposed fails the test on its own.
    final pending = Completer<UserResponse>();
    when(() => repo.findById(any())).thenAnswer((_) => pending.future);
    addTearDown(() => pending.complete(_user()));

    await pumpProfile(tester);
    // Deliberately not completing `pending` — the profile has not
    // resolved yet.
    await tester.tap(find.byKey(const ValueKey('edit-profile')));
    await tester.pump();

    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('should_log_out_and_return_to_landing_when_keluar_is_tapped', (
    tester,
  ) async {
    when(() => repo.findById(any())).thenAnswer((_) async => _user());

    await pumpProfile(tester);
    // "Keluar" sits below the fold on the default 800x600 test surface.
    final keluar = find.text('Keluar');
    await tester.ensureVisible(keluar);
    await tester.pumpAndSettle();
    await tester.tap(keluar);
    await tester.pumpAndSettle();

    expect(auth.loggedOut, isTrue);
  });

  group('membership card', () {
    testWidgets('hides Perpanjang outside the renewal window', (tester) async {
      when(() => repo.findById(any())).thenAnswer(
        (_) async => _subscribedUser(
          const SubscriptionInfo(
            planName: 'Bulanan',
            status: 'premium',
            daysLeft: 20,
          ),
        ),
      );

      await pumpProfile(tester);

      expect(find.text('Bulanan'), findsOneWidget);
      expect(find.text('Perpanjang'), findsNothing);
    });

    testWidgets('shows Perpanjang inside the renewal window', (tester) async {
      when(() => repo.findById(any())).thenAnswer(
        (_) async => _subscribedUser(
          const SubscriptionInfo(
            planName: 'Bulanan',
            status: 'premium',
            daysLeft: 5,
            canRenew: true,
          ),
        ),
      );

      await pumpProfile(tester);

      expect(find.text('Perpanjang'), findsOneWidget);
    });

    testWidgets(
      'an auto-renewing subscription shows its renewal date, no button',
      (tester) async {
        await initializeDateFormatting('id_ID');
        when(() => repo.findById(any())).thenAnswer(
          (_) async => _subscribedUser(
            SubscriptionInfo(
              planName: 'Bulanan',
              status: 'premium',
              expiresAt: DateTime(2026, 10, 31, 12),
              provider: 'google_play',
              autoRenew: true,
            ),
          ),
        );

        await pumpProfile(tester);

        expect(
          find.text('Diperpanjang otomatis pada 31 Okt 2026'),
          findsOneWidget,
        );
        expect(find.text('Perpanjang'), findsNothing);
      },
    );
  });

  group('page content', () {
    testWidgets('shows the parent, the family and the account rows', (
      tester,
    ) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());

      await pumpProfile(tester);

      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('budi@example.test'), findsOneWidget);
      expect(find.text('Keluarga'), findsOneWidget);
      expect(find.text('Ani'), findsOneWidget);
      expect(find.text('Akun'), findsOneWidget);
      expect(find.text('Riwayat pembayaran'), findsOneWidget);
      // Phone and address are edited in the sheet, not listed here.
      expect(find.text('Nomor telepon'), findsNothing);
      expect(find.text('Alamat pengiriman'), findsNothing);
      expect(find.text('Hapus akun'), findsOneWidget);
      expect(
        find.text('Semua data keluarga ikut dihapus permanen.'),
        findsOneWidget,
      );
    });

    testWidgets('without children there is nothing to manage', (tester) async {
      when(() => repo.findById(any())).thenAnswer(
        (_) async => UserResponse(
          id: 'u1',
          name: 'Budi',
          phoneNumber: '',
          emailAddress: 'budi@example.test',
          address: '',
          city: '',
          children: const [],
        ),
      );

      await pumpProfile(tester);

      expect(find.text('Belum ada data anak.'), findsOneWidget);
      expect(find.byKey(const ValueKey('manage-family')), findsNothing);
    });

    testWidgets('the pencil edits the parent only', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());
      ignoreOverflow(tester);

      await pumpProfile(tester);
      await tester.tap(find.byKey(const ValueKey('edit-profile')));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Ubah data orang tua'), findsOneWidget);
      expect(find.text('Nama Kamu (Orang Tua)'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Alamat Lengkap'), findsOneWidget);
      expect(find.text('Nama Anak'), findsNothing);
      expect(find.text('Jenis Kelamin'), findsNothing);
    });

    testWidgets('Kelola edits the child only', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());
      ignoreOverflow(tester);

      await pumpProfile(tester);
      await tester.tap(find.byKey(const ValueKey('manage-family')));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Kelola anak'), findsOneWidget);
      expect(find.text('Nama Anak'), findsOneWidget);
      expect(find.text('Tanggal Lahir Anak'), findsOneWidget);
      expect(find.text('Jenis Kelamin'), findsOneWidget);
      expect(find.text('Nama Kamu (Orang Tua)'), findsNothing);
      expect(find.text('Email'), findsNothing);
    });

    testWidgets('saving one group keeps the other as it was', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());
      when(() => repo.update(any())).thenAnswer((_) async => _user());
      ignoreOverflow(tester);

      await pumpProfile(tester);
      await tester.tap(find.byKey(const ValueKey('manage-family')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      final sent =
          verify(() => repo.update(captureAny())).captured.single
              as UpdateUserRequest;
      // The parent was not shown, and is sent unchanged.
      expect(sent.name, 'Budi');
      expect(sent.phoneNumber, '081234');
      expect(sent.emailAddress, 'budi@example.test');
      expect(sent.child.single.name, 'Ani');
      // The sheet closes and the toast says it worked.
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Profil berhasil diperbarui'), findsOneWidget);
      expect(find.byKey(const ValueKey('toast-success')), findsOneWidget);
    });

    testWidgets('a failed save says so in an error toast', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());
      when(() => repo.update(any())).thenThrow(Exception('offline'));
      ignoreOverflow(tester);

      await pumpProfile(tester);
      await tester.tap(find.byKey(const ValueKey('manage-family')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('toast-error')), findsOneWidget);
      expect(
        find.text('Sedang terjadi kesalahan, silakan coba beberapa saat lagi'),
        findsOneWidget,
      );
    });

    testWidgets('without a subscription Premium is offered', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());

      await pumpProfile(tester);

      expect(find.text('Akses Premium'), findsOneWidget);
      expect(
        find.text('Belum aktif. Satu langganan untuk seluruh keluarga.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Lihat Akses Premium'));
      await tester.tap(find.text('Lihat Akses Premium'));
      await tester.pumpAndSettle();
      expect(find.text('premium-null'), findsOneWidget);
    });

    testWidgets('a subscriber is not offered Premium again', (tester) async {
      when(() => repo.findById(any())).thenAnswer(
        (_) async => _subscribedUser(
          const SubscriptionInfo(
            planName: 'Bulanan',
            status: 'premium',
            daysLeft: 20,
          ),
        ),
      );

      await pumpProfile(tester);

      expect(find.text('Lihat Akses Premium'), findsNothing);
      expect(
        find.text('20 hari lagi sebelum masa aktif berakhir'),
        findsOneWidget,
      );
    });

    testWidgets('payment history opens', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());

      await pumpProfile(tester);
      await tester.ensureVisible(find.text('Riwayat pembayaran'));
      await tester.tap(find.text('Riwayat pembayaran'));
      await tester.pumpAndSettle();

      expect(find.text('payment-history'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      when(() => repo.findById(any())).thenAnswer((_) async => _user());
      await pumpProfile(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('childAgeText', () {
    final now = DateTime(2026, 12, 9);

    test('months under a year', () {
      expect(childAgeText('2026-07-09', now: now), '5 bulan');
      expect(childAgeText('2026-07-10', now: now), '4 bulan');
      expect(childAgeText('2026-12-09', now: now), '0 bulan');
    });

    test('years from the first birthday', () {
      expect(childAgeText('2025-12-09', now: now), '1 tahun');
      expect(childAgeText('2022-06-01', now: now), '4 tahun');
    });

    test('a date in the future or unreadable gives no nonsense', () {
      expect(childAgeText('2027-01-01', now: now), '0 bulan');
      expect(childAgeText('bukan tanggal', now: now), '');
    });
  });
}
