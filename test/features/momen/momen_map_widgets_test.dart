import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_defaults.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/map/month_sheet.dart';
import 'package:arunika_app/features/momen/ui/map/year_map_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Moment m(
  String id,
  DateTime date, {
  bool locked = false,
  MomentTag tag = MomentTag.bebas,
}) => Moment(
  id: id,
  childId: 'c1',
  tag: tag,
  source: 'manual',
  momentDate: date,
  body: MomentBody(
    title: id,
    tag: tag,
    momentDate: date,
    authorLabel: AuthorLabel.bunda,
    locked: locked,
  ),
  updatedAt: DateTime.utc(2026, 1, 1),
);

final content = MomenContent.fromJson(momenDefaultContent);

YearMap sample() => YearMap.build(
  birth: DateTime(2026, 1, 15),
  today: DateTime(2026, 6, 20),
  moments: [
    m('Senyum', DateTime(2026, 2, 20)),
    m('Mandi', DateTime(2026, 3, 20), locked: true),
    for (var i = 0; i < 3; i++) m('Guling$i', DateTime(2026, 5, 16 + i)),
  ],
  media: {
    'Mandi': const [
      MomentMedia(
        momentId: 'Mandi',
        n: 0,
        kind: 'photo',
        thumbPath: '/secret.jpg',
      ),
    ],
  },
  events: content.events,
);

void main() {
  Future<List<int>> pump(
    WidgetTester tester, {
    bool reduceMotion = true,
    YearMap? map,
    MomenMapTheme? theme,
    VoidCallback? onLetters,
  }) async {
    final tapped = <int>[];
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Scaffold(
            body: SingleChildScrollView(
              child: YearMapCanvas(
                map: map ?? sample(),
                theme: theme ?? content.mapTheme(1),
                onLetters: onLetters,
                childName: 'Nara',
                art: (url, width, height) =>
                    SizedBox(width: width, height: height),
                onStop: tapped.add,
              ),
            ),
          ),
        ),
      ),
    );
    return tapped;
  }

  testWidgets('shows the path, pins, flags and where the child is', (
    tester,
  ) async {
    await pump(tester);
    await tester.pumpAndSettle();
    expect(find.text('Tahun pertama Nara'), findsOneWidget);
    expect(find.text('Lahir'), findsOneWidget);
    expect(find.text('Nara di sini · 5 bulan'), findsOneWidget);
    expect(find.text('Ulang tahun ke-1'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('note-pin-1')),
      findsOneWidget,
      reason: 'no photo: a folded note',
    );
    expect(find.text('Catatan'), findsNWidgets(2), reason: 'months 1 and 4 have notes only');
    expect(find.text('Tedhak siten'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    expect(find.byKey(const ValueKey('pin-count-4')), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsOneWidget);
    expect(
      find.byType(Image),
      findsNothing,
      reason: 'a locked photo is never loaded',
    );
    // Past months without a moment invite a photo, without blame.
    expect(find.text('+ Tambah foto'), findsNWidgets(2));
    expect(find.textContaining('terlewat'), findsNothing);
  });

  testWidgets('long tradition names stay on the map', (tester) async {
    await pump(tester);
    for (final name in [
      'Aqiqah',
      'Selapanan',
      'Cukur rambut',
      'Nyelangkatan\n/ Telonan',
      'Tedhak siten',
    ]) {
      final r = tester.getRect(find.text(name));
      expect(r.left, greaterThanOrEqualTo(0), reason: name);
      expect(r.right, lessThanOrEqualTo(390), reason: name);
    }
  });

  testWidgets('each stone is a labelled button that opens its month', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final tapped = await pump(tester);
    expect(find.bySemanticsLabel('Usia 4 bulan, 3 momen'), findsOneWidget);
    expect(find.bySemanticsLabel('Lahir, 0 momen'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stone-4')));
    expect(tapped, [4]);
    handle.dispose();
  });

  testWidgets('moves only when the phone allows motion', (tester) async {
    await pump(tester, reduceMotion: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await pump(tester);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a moment with no photo is a folded note, never a photo', (
    tester,
  ) async {
    final map = YearMap.build(
      birth: DateTime(2026, 1, 15),
      today: DateTime(2026, 6, 20),
      moments: [
        m('Timbang', DateTime(2026, 5, 20), tag: MomentTag.ukur),
        m('Ocehan', DateTime(2026, 5, 22)),
      ],
      events: content.events,
    );
    await pump(tester, map: map);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note-pin-4')), findsOneWidget);
    expect(find.byKey(const ValueKey('pin-count-4')), findsOneWidget);
    expect(find.text('Ukur'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  group('letters', () {
    final env = LetterEnvelope(
      title: 't',
      authorLabel: AuthorLabel.bunda,
      writtenAt: DateTime(2026, 2, 1),
      openRule: 'date',
      openOn: DateTime(2026, 9, 15),
      sealed: 'x',
    );
    Moment letter(String id, DateTime openOn) => Moment(
      id: id,
      childId: 'c1',
      kind: 'letter',
      momentDate: DateTime(2026, 2, 1),
      letter: LetterEnvelope(
        title: 't',
        authorLabel: AuthorLabel.bunda,
        writtenAt: env.writtenAt,
        openRule: 'date',
        openOn: openOn,
        sealed: 'x',
      ),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    YearMap withLetters(List<Moment> l) => YearMap.build(
      birth: DateTime(2026, 1, 15),
      today: DateTime(2026, 6, 20),
      letters: l,
      events: content.events,
    );

    testWidgets(
      'the post box carries the number of sealed letters and opens them',
      (tester) async {
        var opened = 0;
        await pump(
          tester,
          map: withLetters([
            letter('a', DateTime(2026, 9, 15)),
            letter('b', DateTime(2026, 11, 15)),
          ]),
          onLetters: () => opened++,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('post-box-count')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('post-box')));
        expect(opened, 1);
      },
    );

    testWidgets('a sealed envelope shows only its open date', (tester) async {
      var opened = 0;
      await pump(
        tester,
        map: withLetters([letter('a', DateTime(2026, 9, 15))]),
        onLetters: () => opened++,
      );
      await tester.pumpAndSettle();
      expect(find.text('Buka 15 Sep 2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('letter-8')));
      expect(opened, 1);
    });

    testWidgets('an opened letter is a faded open envelope', (tester) async {
      await pump(
        tester,
        map: withLetters([letter('a', DateTime(2026, 4, 15))]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dibuka 15 Apr'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('post-box-count')),
        findsNothing,
        reason: 'no sealed letters left',
      );
    });
  });

  testWidgets('every year has its own label colours and position', (
    tester,
  ) async {
    final night = content.mapTheme(8);
    await pump(tester, theme: night);
    await tester.pumpAndSettle();
    final label = tester.widget<Text>(find.text('Ulang tahun ke-8'));
    expect(label.style?.color, night.ink);
    expect(
      tester.getTopLeft(find.text('Ulang tahun ke-8')).dy,
      closeTo(night.labelY + 3, 6),
    );
  });

  testWidgets('the month sheet shows a note tile for a moment with no photo', (
    tester,
  ) async {
    final map = YearMap.build(
      birth: DateTime(2026, 1, 15),
      today: DateTime(2026, 6, 20),
      moments: [m('Timbang', DateTime(2026, 5, 20), tag: MomentTag.ukur)],
      events: content.events,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthSheet(
            stop: map.stops[4],
            today: DateTime(2026, 6, 20),
            onOpen: (_) {},
            onAdd: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Ukur'), findsOneWidget);
    expect(find.byIcon(Icons.sticky_note_2_outlined), findsOneWidget);
  });

  testWidgets('the month sheet lists the month and adds a moment in it', (
    tester,
  ) async {
    DateTime? added;
    var chart = false;
    final stop = sample().stops[4];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthSheet(
            stop: stop,
            today: DateTime(2026, 6, 20),
            measurement: 'Timbang: 7,1 kg · 65 cm',
            onOpen: (_) {},
            onChart: () => chart = true,
            onAdd: (d) => added = d,
          ),
        ),
      ),
    );
    expect(find.text('Usia 4 bulan'), findsOneWidget);
    expect(find.text('15 Mei – 14 Jun 2026 · 3 momen'), findsOneWidget);
    expect(find.text('Timbang: 7,1 kg · 65 cm'), findsOneWidget);
    await tester.tap(find.text('Grafik'));
    expect(chart, isTrue);
    await tester.tap(find.text('Tambah momen di bulan ini'));
    expect(added, DateTime(2026, 5, 15));
  });
}
