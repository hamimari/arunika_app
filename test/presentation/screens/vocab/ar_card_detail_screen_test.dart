import 'dart:async';

import 'package:arunika_app/data/models/response/ar_card_category.dart';
import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:arunika_app/presentation/screens/vocab/ar_card_detail_screen.dart';
import 'package:arunika_app/presentation/screens/vocab/ar_card_detail_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockPlayer extends Mock implements AudioPlayer {}

class _MockObserver extends Mock implements NavigatorObserver {}

/// A player whose state the test drives by hand.
class _FakeAudio {
  final player = _MockPlayer();
  final states = StreamController<PlayerState>.broadcast();
  final loaded = <String>[];
  int plays = 0;
  int stops = 0;
  bool failLoad = false;

  _FakeAudio() {
    when(() => player.playerStateStream).thenAnswer((_) => states.stream);
    when(() => player.play()).thenAnswer((_) async {
      plays++;
      states.add(PlayerState(true, ProcessingState.ready));
    });
    when(() => player.stop()).thenAnswer((_) async {
      stops++;
      states.add(PlayerState(false, ProcessingState.idle));
    });
    when(() => player.dispose()).thenAnswer((_) async {});
  }

  void finish() => states.add(PlayerState(true, ProcessingState.completed));

  Future<void> load(AudioPlayer _, String url) async {
    if (failLoad) throw Exception('offline');
    loaded.add(url);
  }
}

const _animals = ArCardCategory(id: 'cat-1', name: 'Hewan');

const _lead = 'Alpaka tetap hangat di gunung yang dingin, lho!';
const _rest =
    'Bulu alpaka punya banyak rongga kecil berisi udara yang menahan panas '
    'tubuh. Karena itu alpaka nyaman di pegunungan Andes yang dingin. '
    'Bulunya juga tidak gatal seperti wol domba.';

ArCardResponse _card({
  String id = 'alpaca',
  String title = 'Alpaka',
  String description = 'Hewan dari pegunungan.',
  List<ArCardFact> facts = const [
    ArCardFact(text: '$_lead $_rest', audioUrl: 'https://x/1.mp3'),
    ArCardFact(text: 'Alpaka suka berkelompok.'),
    ArCardFact(text: 'Alpaka makan rumput.', audioUrl: 'https://x/3.mp3'),
  ],
  String? categoryId = 'cat-1',
}) => ArCardResponse(
  id: id,
  title: title,
  emoji: '🦙',
  fileUrl: 'https://x/model.glb',
  isUnlocked: true,
  audioUrl: 'https://x/sound.mp3',
  description: description,
  facts: facts,
  categoryId: categoryId,
  categoryRef: categoryId == null ? null : _animals,
);

void main() {
  late _FakeAudio audio;

  setUpAll(() {
    registerFallbackValue(
      MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    audio = _FakeAudio();
  });

  Future<void> pump(
    WidgetTester tester,
    ArCardResponse card, {
    Size size = const Size(390, 844),
    double textScale = 1,
    NavigatorObserver? observer,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [?observer],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: ArCardDetailScreen(
          card: card,
          audioPlayer: audio.player,
          loadAudio: audio.load,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<void> tap(WidgetTester tester, String name) async {
    await tester.tap(key(name));
    await tester.pump();
  }

  group('FactText', () {
    test('the first sentence leads and the rest is detail', () {
      final fact = FactText.of(const [ArCardFact(text: '$_lead $_rest')])!;

      expect(fact.lead, _lead);
      expect(fact.detail, [_rest]);
    });

    test('other facts follow as their own paragraphs', () {
      final fact = FactText.of(const [
        ArCardFact(text: 'Satu. Dua.'),
        ArCardFact(text: 'Tiga.'),
      ])!;

      expect(fact.lead, 'Satu.');
      expect(fact.detail, ['Dua.', 'Tiga.']);
    });

    test('one sentence has no detail', () {
      final fact = FactText.of(const [ArCardFact(text: 'Hanya satu')])!;

      expect(fact.lead, 'Hanya satu');
      expect(fact.detail, isEmpty);
    });

    test('blank facts are ignored, and none gives nothing', () {
      expect(FactText.of(const [ArCardFact(text: '  ')]), isNull);
      expect(FactText.of(const []), isNull);
    });

    test('a number with a point is not the end of a sentence', () {
      final fact = FactText.of(const [
        ArCardFact(text: 'Tingginya 1.5 meter. Lucu.'),
      ])!;

      expect(fact.lead, 'Tingginya 1.5 meter.');
    });
  });

  group('content', () {
    testWidgets('shows name, category, the fact and the AR button', (
      tester,
    ) async {
      await pump(tester, _card());

      expect(find.text('Alpaka'), findsOneWidget);
      expect(find.text('Hewan'), findsOneWidget);
      expect(find.text('Fakta seru'), findsOneWidget);
      expect(find.text(_lead), findsOneWidget);
      expect(find.text('Hidupkan dengan AR'), findsOneWidget);
      expect(find.bySemanticsLabel('Kembali'), findsOneWidget);
    });

    testWidgets('the detail is cut short until "Baca selengkapnya"', (
      tester,
    ) async {
      await pump(tester, _card());
      final shut = tester.getSize(key('fact-detail-0')).height;

      expect(find.text('Baca selengkapnya'), findsOneWidget);
      // The other facts wait behind the button.
      expect(find.text('Alpaka suka berkelompok.'), findsNothing);

      await tester.tap(key('read-more'));
      await tester.pumpAndSettle();

      expect(tester.getSize(key('fact-detail-0')).height, greaterThan(shut));
      expect(find.text('Alpaka suka berkelompok.'), findsOneWidget);
      expect(find.text('Alpaka makan rumput.'), findsOneWidget);
      expect(find.text('Tutup'), findsOneWidget);

      // Long text scrolls above the AR button; "Tutup" is at its end.
      await tester.ensureVisible(key('read-more'));
      await tester.tap(key('read-more'));
      await tester.pumpAndSettle();
      expect(find.text('Alpaka suka berkelompok.'), findsNothing);
      expect(find.text('Baca selengkapnya'), findsOneWidget);
    });

    testWidgets('a short fact has nothing to open', (tester) async {
      await pump(
        tester,
        _card(facts: const [ArCardFact(text: 'Alpaka hangat. Bulunya tebal.')]),
      );

      expect(find.text('Bulunya tebal.'), findsOneWidget);
      expect(key('read-more'), findsNothing);
    });

    testWidgets('one sentence is only the lead', (tester) async {
      await pump(
        tester,
        _card(facts: const [ArCardFact(text: 'Alpaka hangat.')]),
      );

      expect(find.text('Alpaka hangat.'), findsOneWidget);
      expect(key('read-more'), findsNothing);
    });

    testWidgets('without facts the description is the fact', (tester) async {
      await pump(
        tester,
        _card(facts: const [], description: 'Hewan dari pegunungan. Ramah.'),
      );

      expect(find.text('Hewan dari pegunungan.'), findsOneWidget);
      expect(find.text('Ramah.'), findsOneWidget);
    });

    testWidgets('a card with nothing to tell has no fact card', (tester) async {
      await pump(tester, _card(facts: const [], description: ''));

      expect(find.text('Fakta seru'), findsNothing);
      expect(find.text('Hidupkan dengan AR'), findsOneWidget);
    });

    testWidgets('a card without a category has no pill', (tester) async {
      await pump(tester, _card(categoryId: null));

      expect(key('category-pill'), findsNothing);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await pump(tester, _card(), size: const Size(320, 568), textScale: 2);
      expect(tester.takeException(), isNull);

      await tester.tap(key('read-more'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The button stays reachable, with the long text scrolling above it.
      expect(find.text('Hidupkan dengan AR').hitTestable(), findsOneWidget);
    });
  });

  group('reading aloud', () {
    testWidgets('nothing plays by itself', (tester) async {
      await pump(tester, _card());

      expect(audio.plays, 0);
      expect(audio.loaded, isEmpty);
    });

    testWidgets('the speaker reads the recordings one after the other', (
      tester,
    ) async {
      await pump(tester, _card());

      await tap(tester, 'speak-facts');
      expect(audio.loaded, ['https://x/1.mp3']);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

      audio.finish();
      await tester.pump();
      expect(audio.loaded, ['https://x/1.mp3', 'https://x/3.mp3']);
      expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

      audio.finish();
      await tester.pump();
      expect(find.byIcon(Icons.stop_rounded), findsNothing);
      expect(audio.loaded.length, 2);
    });

    testWidgets('tapping it while it reads stops it', (tester) async {
      await pump(tester, _card());
      await tap(tester, 'speak-facts');
      final stops = audio.stops;

      await tap(tester, 'speak-facts');

      expect(audio.stops, greaterThan(stops));
      expect(find.byIcon(Icons.stop_rounded), findsNothing);
      // The next recording does not start after a stop.
      audio.finish();
      await tester.pump();
      expect(audio.loaded, ['https://x/1.mp3']);
    });

    testWidgets('no recording, no speaker', (tester) async {
      await pump(
        tester,
        _card(facts: const [ArCardFact(text: 'Alpaka hangat.')]),
      );

      expect(key('speak-facts'), findsNothing);
    });

    testWidgets('a recording that cannot load says so and resets', (
      tester,
    ) async {
      await pump(tester, _card());
      audio.failLoad = true;

      await tap(tester, 'speak-facts');
      await tester.pump();

      expect(find.text('Suara belum bisa diputar.'), findsOneWidget);
      expect(find.byIcon(Icons.stop_rounded), findsNothing);
    });

    testWidgets('opening AR stops the sound', (tester) async {
      final observer = _MockObserver();
      await pump(tester, _card(), observer: observer);
      await tap(tester, 'speak-facts');
      final stops = audio.stops;
      clearInteractions(observer);

      await tester.tap(find.text('Hidupkan dengan AR'));
      // The AR view itself cannot run in a test; only the push is checked.
      verify(() => observer.didPush(any(), any())).called(1);
      expect(audio.stops, greaterThan(stops));
    });

    testWidgets('leaving the page releases the player', (tester) async {
      await pump(tester, _card());
      await tap(tester, 'speak-facts');

      await tester.pumpWidget(const SizedBox());

      verify(() => audio.player.dispose()).called(1);
    });
  });

  group('favourite', () {
    testWidgets('is saved on the phone and removed again', (tester) async {
      await pump(tester, _card());
      expect(find.bySemanticsLabel('Simpan ke favorit'), findsOneWidget);

      await tap(tester, 'favorite');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Hapus dari favorit'), findsOneWidget);

      // Reopened: still saved.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, _card());
      expect(find.bySemanticsLabel('Hapus dari favorit'), findsOneWidget);

      await tap(tester, 'favorite');
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('favorite_ar_cards'), isEmpty);
      expect(find.bySemanticsLabel('Simpan ke favorit'), findsOneWidget);
    });

    testWidgets('belongs to that card only', (tester) async {
      SharedPreferences.setMockInitialValues({
        'favorite_ar_cards': ['someone-else'],
      });
      await pump(tester, _card());

      expect(find.bySemanticsLabel('Simpan ke favorit'), findsOneWidget);
    });
  });
}
