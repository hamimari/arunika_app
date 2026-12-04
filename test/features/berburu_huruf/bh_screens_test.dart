import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/hub_section.dart';
import 'package:arunika_app/features/berburu_huruf/ui/laporan_screen.dart';
import 'package:arunika_app/features/berburu_huruf/ui/mission_screen.dart';
import 'package:arunika_app/features/berburu_huruf/ui/paywall_sheet.dart';
import 'package:arunika_app/features/berburu_huruf/ui/susun_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bh.dart';

Future<void> pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> hunt(WidgetTester tester, BhSession s) async {
  await pump(tester, MissionScreen(session: s, letter: 'B'));
  await tap(tester, find.text('Foto bendanya'));
  await tap(tester, find.text('shoot'));
}

void main() {
  testWidgets('the hub offers the free hunt', (tester) async {
    Set<String>? letters;
    await pump(
      tester,
      Scaffold(
        body: BhHubSection(
          childId: 'c1',
          loader: (_) async => fakeSession(),
          onKamusLetters: (l) => letters = l,
        ),
      ),
    );
    expect(find.text('Mulai berburu'), findsOneWidget);
    expect(find.text('Gratis 1 kali hari ini'), findsOneWidget);
    expect(find.text('Kamus Rumahku'), findsOneWidget);
    expect(letters, isEmpty);
  });

  testWidgets('a right object can be spelled and saved', (tester) async {
    final api = FakeBhApi();
    final s = fakeSession(
      api: api,
      recognizer: FakeRecognizer(const [BhLabel('ball', 0.9)]),
    );
    await hunt(tester, s);
    expect(find.text('Benar! Huruf B'), findsOneWidget);
    await tap(tester, find.text('Eja berikutnya'));
    expect(find.byKey(const ValueKey('bh-spell-0-lit')), findsOneWidget);
    expect(find.byKey(const ValueKey('bh-spell-2')), findsOneWidget);
    await tap(tester, find.text('Simpan ke Kamus Rumahku'));
    expect(find.text('Tersimpan di Kamus ✓'), findsOneWidget);
    expect(api.calls, contains('syncKamus'));
  });

  testWidgets('another letter is explained and can be reported', (
    tester,
  ) async {
    final api = FakeBhApi();
    await hunt(
      tester,
      fakeSession(
        api: api,
        recognizer: FakeRecognizer(const [BhLabel('cup', 0.9)]),
      ),
    );
    expect(find.text('Hmm, ini gelas!'), findsOneWidget);
    expect(find.text('Gelas dimulai dengan huruf G, bukan B.'), findsOneWidget);
    await tap(tester, find.text('Bukan gelas? Beri tahu kami'));
    expect(api.calls, contains('report'));
  });

  testWidgets('an unsafe object is never spelled', (tester) async {
    await hunt(
      tester,
      fakeSession(recognizer: FakeRecognizer(const [BhLabel('knife', 0.9)])),
    );
    expect(find.textContaining('Minta Ayah atau Ibu'), findsOneWidget);
    expect(find.text('Eja berikutnya'), findsNothing);
  });

  testWidgets('the picker offers pictures', (tester) async {
    await hunt(tester, fakeSession());
    expect(find.text('Ini apa?'), findsOneWidget);
    await tap(tester, find.text('Bukan semuanya'));
    expect(find.text('Belum ketemu'), findsOneWidget);
  });

  testWidgets('levels 2 and 3 are premium; used quota paywalls', (
    tester,
  ) async {
    final paywalls = <String>[];
    final api = FakeBhApi();
    await pump(
      tester,
      MissionScreen(
        session: fakeSession(api: api, paywalls: paywalls),
        letter: 'B',
      ),
    );
    await tap(tester, find.text('Level 2 Suku kata'));
    api
      ..failStatus = 402
      ..failBody = {'reason': 'quota'};
    await tap(tester, find.text('Foto bendanya'));
    expect(paywalls, hasLength(2));
  });

  testWidgets('Susun keeps a wrong letter out of the slot', (tester) async {
    var built = false;
    await pump(
      tester,
      SusunScreen(
        session: fakeSession(),
        word: bola,
        tiles: const ['a', 'l', 'o', 'b'],
        onBuilt: () => built = true,
      ),
    );
    await tap(tester, find.byKey(const ValueKey('bh-letter-0')));
    expect(find.text('_'), findsNWidgets(4));
    for (final i in [3, 2, 1, 0]) {
      await tap(tester, find.byKey(ValueKey('bh-letter-$i')));
    }
    expect(built, isTrue);
  });

  testWidgets('a free report shows totals and invites premium', (tester) async {
    await pump(tester, LaporanScreen(session: fakeSession()));
    expect(find.text('benda ditemukan'), findsOneWidget);
    expect(find.text('Lihat Akses Premium'), findsOneWidget);
    expect(find.text('Sesuai tujuan PAUD'), findsNothing);
  });

  testWidgets('a premium report shows goals and exports the Kamus', (
    tester,
  ) async {
    final api = FakeBhApi()
      ..reportBody = {
        'full': true,
        'letters': [
          {
            'letter': 'B',
            'mastery': 'lancar',
            'found': 2,
            'words': ['bola'],
          },
        ],
        'goals': [
          {'key': 'suku_kata', 'status': 'done', 'progress': 1},
        ],
        'suggestion': {
          'letter': 'B',
          'confused_with': 'D',
          'words': ['buku'],
        },
      };
    List<int>? shared;
    await pump(
      tester,
      LaporanScreen(
        session: fakeSession(api: api, quota: const BhQuota(premium: true)),
        sharePdf: (pdf) async => shared = pdf,
      ),
    );
    expect(find.text('Mengenal suku kata'), findsOneWidget);
    expect(find.textContaining('tertukar dengan D'), findsOneWidget);
    await tap(tester, find.text('Ekspor Kamus Rumahku (PDF)'));
    expect(shared, isNotNull);
    await tap(tester, find.byType(Switch));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('the paywall sheet names the child', (tester) async {
    bool? go;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              go = await showBhPaywall(context, childName: 'Dina'),
          child: const Text('open'),
        ),
      ),
    );
    await tap(tester, find.text('open'));
    expect(find.text('Dina sudah menemukan 1 benda hari ini!'), findsOneWidget);
    await tap(tester, find.text('Lihat paket langganan'));
    expect(go, isTrue);
  });
}
