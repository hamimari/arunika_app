import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/features/report/bloc/learning_report_cubit.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/report/ui/belajar_report_view.dart';
import 'package:arunika_app/features/report/ui/home_week_card.dart';
import 'package:arunika_app/features/report/ui/huruf_report_screen.dart';
import 'package:arunika_app/features/report/ui/tumbuh_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_report.dart';

class _FlagApi extends Mock implements FeatureFlagApi {}

void main() {
  late FakeReportApi api;
  var enabled = true;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    api = FakeReportApi();
    enabled = true;
    tumbuhSegment.value = TumbuhSegment.learning;
  });

  LearningReportCubit cubit() => LearningReportCubit(
    repository: ReportRepository(api: api, childId: () async => 'c1'),
    enabled: () => enabled,
  );

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    LearningReportCubit? c,
  }) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => c ?? cubit(),
        child: MaterialApp(home: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget view() =>
      Scaffold(body: BelajarReportView(deviceId: () async => 'd1'));

  testWidgets('free: locked tips and the banner', (tester) async {
    await pump(tester, view());
    expect(find.text('Saran tersedia di Akses Premium'), findsNWidgets(2));
    expect(find.textContaining('ada di Akses Premium.'), findsOneWidget);
    expect(find.text('Belum dimainkan minggu ini'), findsOneWidget);
    expect(find.textContaining('Tablet ini (42 mnt)'), findsOneWidget);
  });

  testWidgets('premium: tips and no banner; the switch saves', (tester) async {
    api.premium = true;
    await pump(tester, view());
    expect(find.text('Tip huruf.'), findsOneWidget);
    expect(find.textContaining('ada di Akses Premium.'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(api.saved, [false]);
    expect(find.text('Ringkasan mingguan dimatikan.'), findsOneWidget);
  });

  testWidgets('never played', (tester) async {
    api.played = false;
    await pump(tester, view());
    expect(
      find.text('Laporan muncul setelah hamiz bermain Huruf atau Angka.'),
      findsOneWidget,
    );
    expect(find.text('Buka Belajar'), findsOneWidget);
  });

  test('week stepping, offline cache, and a failed switch reverts', () async {
    final c = cubit();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.state.status, LearningStatus.ready);
    await c.previousWeek();
    expect(api.weeks.last, '2026-W46');
    await c.nextWeek();
    expect(api.weeks.last, '2026-W47');

    api.failSave = true;
    expect(await c.setWeeklySummary(false), isFalse);
    expect(c.state.weeklySummary, isTrue);

    await c.showWeek(null);
    api.offline = true;
    await c.load();
    expect(c.state.status, LearningStatus.offline);
    expect(c.state.savedAt, isNotNull);
    await c.showWeek('2026-W40');
    expect(c.state.status, LearningStatus.error);
    await c.close();
  });

  test('hidden when the flag is off', () async {
    enabled = false;
    final c = cubit();
    await c.load();
    expect(c.state.status, LearningStatus.hidden);
    expect(api.weeks, isEmpty);
    await c.close();
  });

  testWidgets('Tumbuh shows segments only when both are on', (tester) async {
    Future<void> show(Map<String, bool> flags) async {
      final flagApi = _FlagApi();
      when(flagApi.fetchFlags).thenAnswer((_) async => flags);
      final notifier = FeatureFlagsNotifier(flagApi);
      await notifier.refresh();
      await pump(
        tester,
        TumbuhScreen(
          flags: notifier,
          growth: const Text('growth only'),
          embeddedGrowth: const Text('growth tab'),
          momen: const Text('momen tab'),
          learning: const Text('learning tab'),
        ),
      );
    }

    await show({'report_v1': true, 'growth_tracking': true});
    expect(find.text('learning tab'), findsOneWidget);
    await tester.tap(find.text('Pertumbuhan'));
    await tester.pumpAndSettle();
    expect(find.text('growth tab'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show({'report_v1': true, 'growth_tracking': false});
    expect(find.text('Pertumbuhan'), findsNothing);
    expect(find.text('learning tab'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show({'report_v1': false, 'growth_tracking': true});
    expect(find.text('growth only'), findsOneWidget);

    // Momen adds its segment between Pertumbuhan and Belajar.
    await tester.pumpWidget(const SizedBox());
    tumbuhSegment.value = TumbuhSegment.learning;
    await show({
      'report_v1': true,
      'growth_tracking': true,
      'momen_enabled': true,
    });
    await tester.tap(find.text('Momen'));
    await tester.pumpAndSettle();
    expect(find.text('momen tab'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Pertumbuhan')).dx <
          tester.getTopLeft(find.text('Momen')).dx,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('Momen')).dx <
          tester.getTopLeft(find.text('Belajar')).dx,
      isTrue,
    );
    tumbuhSegment.value = TumbuhSegment.learning;
  });

  testWidgets('Beranda card shows the week and opens Tumbuh', (tester) async {
    var opened = 0;
    await pump(
      tester,
      Scaffold(
        body: HomeWeekCard(deviceId: () async => 'd1', onOpen: () => opened++),
      ),
    );
    expect(find.text('Dimainkan di Tablet ini'), findsOneWidget);
    await tester.tap(find.text('Lihat perkembangan'));
    expect(opened, 1);
  });

  testWidgets('Huruf detail: free is locked', (tester) async {
    await pump(
      tester,
      HurufReportScreen(
        settings: (_) => const SizedBox(),
        load: () async => HurufReport.fromJson({
          'from': '2026-11-16',
          'to': '2026-11-22',
          'totals': {'found': 9},
        }),
      ),
    );
    expect(find.text('Lihat Akses Premium'), findsOneWidget);
    expect(find.text('Penguasaan huruf'), findsNothing);
  });

  testWidgets('Huruf detail: tapping a letter explains it', (tester) async {
    await pump(
      tester,
      HurufReportScreen(
        settings: (_) => const SizedBox(),
        load: () async => HurufReport.fromJson({
          'from': '2026-11-16',
          'to': '2026-11-22',
          'premium': true,
          'totals': {},
          'mastery': [
            for (var i = 0; i < 26; i++)
              {
                'letter': String.fromCharCode(65 + i),
                'state': i == 0 ? 'strong' : 'practice',
              },
          ],
          'goals': [
            {'key': 'bunyi_awal', 'status': 'done'},
          ],
        }),
      ),
    );
    expect(find.text('Huruf A: lancar.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('report-letter-B')));
    await tester.pumpAndSettle();
    expect(find.text('Huruf B: belum.'), findsOneWidget);
  });
}
