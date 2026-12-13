import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/utils/parental_gate_session.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/data/repositories/angka_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/angka/angka_cubit.dart';
import 'package:arunika_app/presentation/screens/angka/angka_report_screen.dart';
import 'package:arunika_app/presentation/screens/angka/angka_screen.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_hub_screen.dart';
import 'package:arunika_app/presentation/screens/home/home_continue_learning.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:arunika_app/presentation/screens/widgets/parental_gate_guard.dart';
import 'package:arunika_app/presentation/screens/widgets/parental_gate_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_angka_api.dart';
import '../../../helpers/fake_belajar_menu.dart';

class _FlagApi extends Mock implements FeatureFlagApi {}

class _Auth extends AuthNotifier {
  bool loggedIn = true;
  @override
  bool get isLoggedIn => loggedIn;
}

class _FakeAudio implements HurufAudio {
  final List<String> played = [];

  @override
  Future<bool> play(String url) async {
    played.add(url);
    return true;
  }

  @override
  void dispose() {}
}

void main() {
  late FakeAngkaApi api;
  late AngkaCubit cubit;
  late _FakeAudio audio;
  late _FlagApi flagApi;
  late FeatureFlagsNotifier flags;
  late _Auth auth;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await locator.reset();
    ParentalGateSession.passed = false;
    api = FakeAngkaApi();
    audio = _FakeAudio();
    flagApi = _FlagApi();
    when(
      () => flagApi.fetchFlags(),
    ).thenAnswer((_) async => {'belajar_angka': true});
    flags = FeatureFlagsNotifier(flagApi);
    await flags.refresh();
    auth = _Auth();
    locator.registerSingleton<AuthNotifier>(auth);
    locator.registerSingleton<FeatureFlagsNotifier>(flags);
    registerBelajarMenu();
    cubit = AngkaCubit(
      repository: AngkaRepository(api, sleep: (_) async {}),
      enabled: () => true,
      childId: () async => 'c1',
      childName: () async => 'hamiz',
    );
  });

  tearDown(() async {
    await cubit.close();
    await locator.reset();
  });

  /// A phone-sized surface, so the number pad is on screen.
  void phone(WidgetTester tester, {Size size = const Size(400, 900)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget app() {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => AngkaScreen(audioFactory: () => audio),
        ),
        GoRoute(
          path: '/premium',
          builder: (context, __) => ParentalGateGuard(
            child: Scaffold(
              body: TextButton(
                onPressed: () => context.pop(),
                child: const Text('paywall'),
              ),
            ),
          ),
        ),
      ],
    );
    return BlocProvider.value(
      value: cubit,
      child: MaterialApp.router(routerConfig: router),
    );
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    if (f.evaluate().isEmpty) {
      // Lazily built list items appear once scrolled to.
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, int n) async {
    for (final ch in '$n'.split('')) {
      await tapKey(tester, 'angka-key-$ch');
    }
    await tapKey(tester, 'angka-key-check');
  }

  int countOf(int q, [String session = 's1']) =>
      api.questionsOf(session)[q].count;

  Future<void> openLevel(WidgetTester tester, String id) =>
      tapKey(tester, 'angka-level-$id');

  testWidgets(
    'a non-subscriber sees the free sample open and the rest locked',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('Belajar Angka'), findsOneWidget);
      expect(find.text('Kenal Angka'), findsOneWidget);
      expect(find.bySemanticsLabel('Angka 3, gratis'), findsOneWidget);
      expect(find.bySemanticsLabel('Angka 7, terkunci'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Level 1, 1–5, Berjajar, Ketik angka, belum dimulai, gratis',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Level 2, 1–10, Tersebar, Ketik angka, terkunci, perlu Akses Premium',
        ),
        findsOneWidget,
      );
      expect(find.text('Mulai'), findsOneWidget);
      expect(
        find.text('Disarankan untuk hamiz (5 th): mulai Level 1'),
        findsOneWidget,
      );
      expect(find.text('Usia 3 tahun'), findsOneWidget);
      expect(find.textContaining('level gratis'), findsNothing);
      expect(find.text('Hitung 1 sampai 5'), findsNothing);
      expect(find.text('Baru: sampai 10, tersebar'), findsOneWidget);
      expect(find.textContaining('Tahap'), findsNothing);
      expect(find.byKey(const ValueKey('angka-settings')), findsNothing);
    },
  );

  testWidgets('a subscriber sees the prerequisite lock', (tester) async {
    api.premium = true;
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Selesaikan Level 1 untuk membuka'), findsOneWidget);
    expect(find.text('Gratis'), findsNothing);

    // Tapping a level behind its prerequisite does nothing.
    await openLevel(tester, 'l2');
    expect(find.textContaining('Soal 1 dari'), findsNothing);
    expect(api.calls.where((c) => c.startsWith('start')), isEmpty);

    // Level 3 is for age 4, which waits on Level 2.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('angka-age-4')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Selesaikan Level 2 untuk membuka'), findsOneWidget);
    expect(find.byKey(const ValueKey('angka-level-l3')), findsNothing);
  });

  testWidgets('a locked tap goes through the parental gate', (tester) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapKey(tester, 'angka-number-7');
    expect(find.byType(ParentalGateScreen), findsOneWidget);
  });

  testWidgets('numbers and levels unlock in place after subscribing', (
    tester,
  ) async {
    ParentalGateSession.passed = true;
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l2');
    expect(find.text('paywall'), findsOneWidget);

    api.premium = true;
    await tester.tap(find.text('paywall'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Angka 7'), findsOneWidget);
    expect(find.text('Selesaikan Level 1 untuk membuka'), findsOneWidget);
  });

  testWidgets('a number card stays quiet until the speaker is tapped', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapKey(tester, 'angka-number-3');

    expect(find.text('tiga'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(audio.played, isEmpty, reason: 'nothing plays on open');

    await tester.tap(find.byKey(const ValueKey('angka-number-sound')));
    await tester.pump();
    expect(audio.played, ['https://media.test/n-3.mp3']);
    await tester.pumpAndSettle();
  });

  testWidgets('a right answer shows the success pop-up with the first-try badge', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');

    expect(find.text('Level 1 · Soal 1 dari 10'), findsOneWidget);
    expect(
      audio.played.single,
      startsWith('https://media.test/'),
      reason: 'the question plays as soon as it shows',
    );
    await tester.tap(find.byKey(const ValueKey('angka-question-speaker')));
    await tester.pump();
    expect(audio.played, hasLength(2), reason: 'the speaker repeats it');
    expect(audio.played.last, audio.played.first);
    audio.played.clear();
    expect(
      tester
          .widget<Material>(
            find.descendant(
              of: find.byKey(const ValueKey('angka-key-check')),
              matching: find.byType(Material),
            ),
          )
          .color,
      isNot(const Color(0xFFC85A1A)),
      reason: 'Periksa is disabled with an empty box',
    );

    await answer(tester, countOf(0));
    expect(find.text('Hebat! Benar!'), findsOneWidget);
    expect(find.text('Benar di percobaan pertama'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    await tester.tap(find.text('Soal berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1 · Soal 2 dari 10'), findsOneWidget);
    expect(audio.played, hasLength(1), reason: 'the next question plays too');
    final star = find.byKey(const ValueKey('angka-first-try-count'));
    expect(find.descendant(of: star, matching: find.text('1')), findsOneWidget);
  });

  testWidgets('a wrong answer shows the hint; the second counts together', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    final n = countOf(0);
    await answer(tester, n + 1);
    expect(find.text('Hampir benar!'), findsOneWidget);
    expect(find.textContaining('Jawabanmu ${n + 1}.'), findsOneWidget);
    expect(
      find.textContaining('satu per satu sambil menyebut'),
      findsOneWidget,
    );
    expect(find.textContaining('{benda}'), findsNothing);
    audio.played.clear();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(audio.played, isEmpty, reason: 'trying again does not replay');

    // The second wrong answer: no pop-up, the pictures are counted aloud
    // one by one, then "Ada n apel!" and the next question.
    await answer(tester, n + 2);
    expect(find.text('Hampir benar!'), findsNothing);
    expect(find.byKey(const ValueKey('angka-key-check')), findsNothing);
    await tester.pump(Duration(milliseconds: 300 + 700 * n));
    await tester.pumpAndSettle();
    expect(audio.played, [
      for (var i = 1; i <= n; i++) 'https://media.test/count-$i.mp3',
    ]);
    expect(find.byKey(const ValueKey('angka-reveal')), findsOneWidget);
    expect(find.textContaining('Ada $n '), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('angka-picture-${n - 1}')),
        matching: find.text('$n'),
      ),
      findsOneWidget,
    );
    await tapKey(tester, 'angka-reveal-next');
    expect(find.text('Level 1 · Soal 2 dari 10'), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('try s1 q1')), hasLength(2));
  });

  testWidgets('Pilih dari 3: a tap answers and a tried number greys out', (
    tester,
  ) async {
    api.levels[0]['answer_mode'] = 'pick3';
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(
      find.text('Pilih jawaban'),
      findsOneWidget,
      reason: 'the row says how the child answers',
    );
    await openLevel(tester, 'l1');
    expect(find.byKey(const ValueKey('angka-key-check')), findsNothing);
    final n = countOf(0);
    final wrong = n == 1 ? 2 : n + 1;
    await tapKey(tester, 'angka-pick-$wrong');
    expect(find.text('Hampir benar!'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Angka $wrong, sudah dicoba'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('angka-pick-$wrong')));
    await tester.pumpAndSettle();
    expect(find.text('Hampir benar!'), findsNothing, reason: 'disabled');
    await tapKey(tester, 'angka-pick-$n');
    expect(find.text('Hebat! Benar!'), findsOneWidget);
  });

  testWidgets('finishing the last level of an age group opens the next', (
    tester,
  ) async {
    api.premium = true;
    phone(tester);
    final repo = AngkaRepository(api, sleep: (_) async {});
    final s1 = await repo.startSession('c1', 'l1');
    final q1 = api.questionsOf(s1.id);
    for (var i = 0; i < q1.length; i++) {
      await repo.recordTry(
        'c1',
        s1.id,
        q: i + 1,
        attempt: 1,
        answer: q1[i].count,
      );
    }
    await repo.complete('c1', s1.id);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l2');
    for (var i = 0; i < 10; i++) {
      await answer(tester, countOf(i, 's2'));
      await tester.tap(find.text('Soal berikutnya'));
      await tester.pumpAndSettle();
    }
    expect(find.text('hamiz sudah bisa menghitung sampai 10!'), findsOneWidget);
    expect(
      find.textContaining('Level untuk usia 4 tahun sekarang terbuka.'),
      findsOneWidget,
    );
    expect(find.text('Nanti saja'), findsOneWidget);
    await tester.tap(find.text('Mulai Level 3'));
    await tester.pumpAndSettle();
    expect(find.text('Level 3 · Soal 1 dari 10'), findsOneWidget);
  });

  testWidgets('starting at age 4: the younger levels are open', (tester) async {
    api.startAge = 4;
    api.levels[2]['is_free'] = true;
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(
      find.text('Disarankan untuk hamiz (5 th): mulai Level 3'),
      findsOneWidget,
    );
    expect(find.text('Lebih mudah, boleh dimainkan'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Level 3, 11–20, Tersebar, Ketik angka, belum dimulai, gratis',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('angka-level-l1')), findsNothing);
    await tapKey(tester, 'angka-age-3');
    expect(find.byKey(const ValueKey('angka-level-l1')), findsOneWidget);
  });

  testWidgets('Laporan Angka: level, accuracy tags and the weak counts', (
    tester,
  ) async {
    api.reportBody = {
      'age': 4,
      'level': 5,
      'range': {'min': 1, 'max': 5},
      'levels_done': 2,
      'levels_total': 4,
      'stars': 5,
      'stars_max': 12,
      'days_played_week': 4,
      'per_count': [
        {'count': 1, 'attempts': 10, 'first_correct_pct': 100},
        {'count': 2, 'attempts': 9, 'first_correct_pct': 96},
        {'count': 3, 'attempts': 8, 'first_correct_pct': 90},
        {'count': 4, 'attempts': 9, 'first_correct_pct': 68},
        {'count': 5, 'attempts': 11, 'first_correct_pct': 54},
      ],
      'per_mode': [
        {
          'mode': 'pick3',
          'attempts': 20,
          'pct': 88,
          'levels': [3, 4],
        },
        {
          'mode': 'pad',
          'attempts': 8,
          'pct': 62,
          'levels': [5],
        },
      ],
      'tracing_done': <int>[],
    };
    await cubit.load();
    phone(tester, size: const Size(400, 1400));
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: AngkaReportScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sekarang di Level 5 (untuk usia 4)'), findsOneWidget);
    expect(find.text('2 dari 4'), findsOneWidget);
    expect(find.text('Lancar'), findsNWidgets(3));
    expect(find.text('Hampir'), findsOneWidget);
    expect(find.text('Perlu latihan'), findsOneWidget);
    expect(
      find.text(
        'hamiz masih sering keliru menghitung 4 dan 5. Angka ini akan lebih sering muncul di soal berikutnya.',
      ),
      findsOneWidget,
    );
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('0 dari 2 rapi'), findsOneWidget, reason: '3 and 7');
    expect(
      find.textContaining('Tidak dinilai dan tidak ada bintang'),
      findsOneWidget,
    );
    expect(find.textContaining('Level 3–4'), findsOneWidget);
    expect(find.textContaining('menghitung 5 sendok'), findsOneWidget);
  });

  testWidgets('tapping pictures numbers them and counts aloud', (tester) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    audio.played.clear();
    await tester.tap(find.byKey(const ValueKey('angka-picture-0')));
    await tester.pump();
    expect(audio.played, ['https://media.test/count-1.mp3']);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('angka-picture-0')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('finishing the free level offers Buka semua level', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    for (var i = 0; i < 10; i++) {
      await answer(tester, countOf(i));
      await tester.tap(find.text('Soal berikutnya'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Hore, level selesai!'), findsOneWidget);
    expect(find.text('10 dari 10 benar di percobaan pertama.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsNWidgets(3),
    );
    expect(find.text('Buka semua level'), findsOneWidget);
    expect(find.text('Main lagi'), findsOneWidget, reason: 'Level 2 is locked');

    await tester.tap(find.text('Kembali ke menu'));
    await tester.pumpAndSettle();
    expect(find.text('Main lagi'), findsOneWidget, reason: 'the level card');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('angka-level-l1')),
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsNWidgets(3),
    );
  });

  testWidgets('subscribers move on to the level they unlocked', (tester) async {
    api.premium = true;
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    for (var i = 0; i < 10; i++) {
      await answer(tester, countOf(i));
      await tester.tap(find.text('Soal berikutnya'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Buka semua level'), findsNothing);
    await tester.tap(find.text('Level berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Level 2 · Soal 1 dari 10'), findsOneWidget);
  });

  testWidgets('closing mid-level keeps the place for Lanjut', (tester) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    for (var i = 0; i < 3; i++) {
      await answer(tester, countOf(i));
      await tester.tap(find.text('Soal berikutnya'));
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'angka-close');
    expect(find.text('3/10 soal'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);

    await openLevel(tester, 'l1');
    expect(find.text('Level 1 · Soal 4 dari 10'), findsOneWidget);
  });

  testWidgets('a complete that fails shows provisional stars', (tester) async {
    phone(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openLevel(tester, 'l1');
    for (var i = 0; i < 10; i++) {
      if (i == 9) api.failCompletes = 4;
      await answer(tester, countOf(i));
      await tester.tap(find.text('Soal berikutnya'));
      await tester.pumpAndSettle();
    }
    expect(
      find.textContaining('Bintang disimpan saat online.'),
      findsOneWidget,
    );
  });

  testWidgets('the question screen fits a 360 dp phone with 140% text', (
    tester,
  ) async {
    phone(tester, size: const Size(360, 640));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 640),
          textScaler: TextScaler.linear(1.4),
        ),
        child: app(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await openLevel(tester, 'l1');
    expect(tester.takeException(), isNull);
    await answer(tester, countOf(0) + 1);
    expect(find.text('Hampir benar!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Tebalkan angka', () {
    /// Drags along a straight stroke given in 300-grid units.
    Future<void> trace(WidgetTester tester, Offset from, Offset to) async {
      final canvas = find.byKey(const ValueKey('tracing-canvas'));
      await tester.ensureVisible(canvas);
      await tester.pumpAndSettle();
      final origin = tester.getTopLeft(canvas);
      final scale = tester.getSize(canvas).width / 300;
      Offset at(Offset p) => origin + p * scale;
      final g = await tester.startGesture(at(from));
      for (var i = 1; i <= 30; i++) {
        await g.moveTo(at(Offset.lerp(from, to, i / 30)!));
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    testWidgets('the grid marks traced digits and counts them', (tester) async {
      api.tracingDone.add(3);
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Angka 3, gratis, sudah ditebalkan'),
        findsOneWidget,
      );
      expect(find.text('1 dari 2 rapi'), findsOneWidget);
    });

    testWidgets('tracing 3 shows no stars and marks it rapi', (tester) async {
      phone(tester, size: const Size(400, 1400));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tapKey(tester, 'angka-number-3');
      expect(find.text('Kenali'), findsNothing, reason: 'Tebalkan only');
      expect(find.text('Angka yang sudah rapi'), findsNothing);
      expect(find.text('Tebalkan angka 3'), findsOneWidget);
      expect(
        find.text('Taruh jarimu di titik 1, lalu ikuti jalannya.'),
        findsOneWidget,
      );

      await trace(tester, const Offset(60, 60), const Offset(240, 60));
      expect(find.text('Rapi sekali!'), findsOneWidget);
      expect(
        find.text(
          'Angka 3 sudah kamu tebalkan sendiri. Besok coba angka 4, ya.',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNothing,
        reason: 'tracing is never scored',
      );
      expect(api.calls, contains('trace 3'));
      expect(find.text('Tebalkan lagi'), findsOneWidget);
      await tester.tap(find.text('Tebalkan lagi'));
      await tester.pumpAndSettle();
      expect(cubit.state.tracingDone, [3]);
      expect(
        find.text('Tebalkan angka 3'),
        findsOneWidget,
        reason: 'stays to trace again',
      );
    });

    testWidgets('a backwards stroke passes with the direction hint', (
      tester,
    ) async {
      api.tracing[3] = [
        {'order': 1, 'label': 'a', 'path': 'M60 60 L240 60'},
        {'order': 2, 'label': 'b', 'path': 'M240 60 L240 240'},
      ];
      phone(tester, size: const Size(400, 1400));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tapKey(tester, 'angka-number-3');
      await trace(tester, const Offset(240, 60), const Offset(60, 60));
      expect(
        find.text('Hampir! Yuk mulai dari titik 1 di atas.'),
        findsOneWidget,
      );
      expect(
        find.text('Rapi sekali!'),
        findsNothing,
        reason: 'one stroke to go',
      );
    });

    testWidgets('10 shows 1 and 0 together, traced one after the other', (
      tester,
    ) async {
      api.premium = true;
      api.tracing[1] = [
        {'order': 1, 'label': 'a', 'path': 'M150 60 L150 240'},
      ];
      api.tracing[0] = [
        {'order': 1, 'label': 'a', 'path': 'M90 60 L210 60'},
      ];
      phone(tester, size: const Size(400, 1400));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tapKey(tester, 'angka-number-10');
      expect(find.text('Tebalkan angka 10'), findsOneWidget);

      await trace(tester, const Offset(55, 60), const Offset(55, 240));
      expect(find.text('Bagus! Sekarang tebalkan angka 0.'), findsOneWidget);
      expect(find.text('Tebalkan angka 10'), findsOneWidget);
      expect(find.text('Rapi sekali!'), findsNothing);

      await trace(tester, const Offset(125, 60), const Offset(245, 60));
      expect(find.text('Rapi sekali!'), findsOneWidget);
      expect(api.calls.where((c) => c.startsWith('trace')), ['trace 10']);
      expect(cubit.state.traced(10), isTrue);
      expect(cubit.state.traced(1), isFalse, reason: 'only 10 was traced');
    });

    testWidgets('an added number is traced from its two digits', (tester) async {
      api.premium = true;
      api.numbers.add({'value': 23, 'name': 'dua puluh tiga', 'is_free': false});
      api.tracing[2] = [
        {'order': 1, 'label': 'a', 'path': 'M150 60 L150 240'},
      ];
      api.tracing[3] = [
        {'order': 1, 'label': 'a', 'path': 'M90 60 L210 60'},
      ];
      phone(tester, size: const Size(400, 1400));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tapKey(tester, 'angka-number-23');
      expect(find.text('Tebalkan angka 23'), findsOneWidget);

      await trace(tester, const Offset(55, 60), const Offset(55, 240));
      await trace(tester, const Offset(125, 60), const Offset(245, 60));

      expect(find.text('Rapi sekali!'), findsOneWidget);
      expect(api.calls.where((c) => c.startsWith('trace')), ['trace 23']);
    });

    testWidgets('the report lists traced numbers, two digits included', (
      tester,
    ) async {
      api.numbers.add({'value': 12, 'name': 'dua belas', 'is_free': false});
      api.tracing[1] = api.tracing[3]!;
      api.tracing[2] = api.tracing[3]!;
      api.tracingDone.addAll([3, 12]);
      await cubit.load();
      phone(tester, size: const Size(400, 1400));
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: const MaterialApp(home: AngkaReportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // 1, 2, 3, 7 and 12 can be traced.
      expect(find.text('2 dari 5 rapi'), findsOneWidget);
      // What a screen reader is told about one chip.
      String chip(int n) => tester
          .widget<Semantics>(
            find
                .ancestor(
                  of: find.byKey(ValueKey('angka-rapi-$n')),
                  matching: find.byType(Semantics),
                )
                .first,
          )
          .properties
          .label!;
      expect(chip(12), 'Angka 12, sudah rapi');
      expect(chip(3), 'Angka 3, sudah rapi');
      expect(chip(1), 'Angka 1, belum dicoba');
      expect(chip(2), 'Angka 2, belum dicoba');
    });

    testWidgets('below the minimum age the number says why', (tester) async {
      api.childAge = 3;
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Tebalkan muncul mulai usia 4 tahun'),
        findsOneWidget,
      );
      await tapKey(tester, 'angka-number-3');
      expect(find.byKey(const ValueKey('angka-trace-done')), findsNothing);
      expect(
        find.byKey(const ValueKey('angka-trace-unavailable')),
        findsOneWidget,
      );
    });

    testWidgets('locked digits are never traceable', (tester) async {
      await cubit.load();
      final seven = cubit.state.numbers.firstWhere((n) => n.value == 7);
      expect(seven.traceable, isTrue);
      expect(cubit.state.canTrace(seven), isFalse);
    });
  });

  group('Belajar hub card', () {
    Widget hub({AngkaCubit? withCubit}) {
      final screen = BelajarHubScreen(onOpen: (_) {});
      return MaterialApp(
        home: withCubit == null
            ? screen
            : BlocProvider.value(value: withCubit, child: screen),
      );
    }

    testWidgets('shows no Premium badge', (tester) async {
      await cubit.load();
      await tester.pumpWidget(hub(withCubit: cubit));
      await tester.pumpAndSettle();
      expect(find.text('Angka'), findsOneWidget);
      expect(
        find.text('Kenal angka, hitung benda, jawab soal'),
        findsOneWidget,
      );
      expect(find.text('Premium'), findsNothing);
    });

    testWidgets('hidden while belajar_angka is off', (tester) async {
      when(
        () => flagApi.fetchFlags(),
      ).thenAnswer((_) async => {'belajar_angka': false});
      await flags.refresh();
      await tester.pumpWidget(hub());
      await tester.pumpAndSettle();
      expect(find.text('Angka'), findsNothing);
      expect(find.text('Kartu AR'), findsOneWidget);
    });

    testWidgets('a guest is asked to sign in', (tester) async {
      auth.loggedIn = false;
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(home: BelajarHubScreen(onOpen: (_) => opened = true)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Angka'));
      await tester.tap(find.text('Angka'));
      await tester.pumpAndSettle();
      expect(opened, isFalse);
      expect(find.textContaining('Belajar Angka'), findsWidgets);
    });
  });

  group('Beranda Lanjutkan belajar', () {
    Widget home() => MaterialApp(
      home: Scaffold(
        body: BlocProvider.value(
          value: cubit,
          child: const HomeContinueLearning(),
        ),
      ),
    );

    testWidgets('shows the level in progress', (tester) async {
      final repo = AngkaRepository(api, sleep: (_) async {});
      final s = await repo.startSession('c1', 'l1');
      final qs = api.questionsOf(s.id);
      for (var i = 0; i < 3; i++) {
        await repo.recordTry(
          'c1',
          s.id,
          q: i + 1,
          attempt: 1,
          answer: qs[i].count,
        );
      }
      await cubit.load();
      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      expect(find.text('Lanjutkan belajar'), findsOneWidget);
      expect(find.text('ANGKA'), findsOneWidget);
      expect(find.text('Hitung 1 sampai 5'), findsOneWidget);
      expect(find.text('3/10 soal'), findsOneWidget);
    });

    testWidgets('hidden with no level in progress', (tester) async {
      await cubit.load();
      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      expect(find.text('Lanjutkan belajar'), findsNothing);
    });
  });
}
