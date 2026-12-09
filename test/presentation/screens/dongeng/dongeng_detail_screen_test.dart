import 'dart:async';

import 'package:arunika_app/data/models/response/dongeng_page.dart';
import 'package:arunika_app/data/models/response/dongeng_response.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

class _MockPlayer extends Mock implements AudioPlayer {}

/// A player whose state the test drives by hand.
class _FakeAudio {
  final player = _MockPlayer();
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final loaded = <String>[];
  int plays = 0;

  _FakeAudio() {
    when(() => player.playerStateStream).thenAnswer((_) => states.stream);
    when(() => player.processingState).thenReturn(ProcessingState.ready);
    when(() => player.play()).thenAnswer((_) async {
      plays++;
      states.add(PlayerState(true, ProcessingState.ready));
    });
    when(() => player.pause()).thenAnswer((_) async {
      states.add(PlayerState(false, ProcessingState.ready));
    });
    when(() => player.stop()).thenAnswer((_) async {
      states.add(PlayerState(false, ProcessingState.idle));
    });
    when(() => player.dispose()).thenAnswer((_) async {});
  }

  /// The narration reached its end.
  void finish() => states.add(PlayerState(true, ProcessingState.completed));

  Future<void> load(AudioPlayer _, String url) async => loaded.add(url);
}

DongengResponse _story({String audioUrl = '', List<String>? pageAudio}) =>
    DongengResponse(
      id: 'story-1',
      title: 'Test Story',
      ageStart: 3,
      ageEnd: 6,
      isFree: true,
      imageUrl: '',
      audioUrl: '',
      duration: '5 min',
      pages: [
        for (var n = 1; n <= 3; n++)
          DongengPage(
            id: 'page-$n',
            dongengId: 'story-1',
            pageNumber: n,
            imageUrl: '', // fails fast to the error placeholder
            text: 'Text $n',
            audioUrl: pageAudio?[n - 1] ?? audioUrl,
          ),
      ],
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      isDeleted: false,
    );

void main() {
  late DongengDetailBloc bloc;

  Future<void> pump(
    WidgetTester tester, {
    String audioUrl = '',
    List<String>? pageAudio,
    _FakeAudio? audio,
  }) async {
    tester.view.physicalSize = const Size(900, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final story = _story(audioUrl: audioUrl, pageAudio: pageAudio);
    bloc = DongengDetailBloc(dongeng: story);
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: DongengDetailScreen(
            dongeng: story,
            audioPlayer: audio?.player,
            loadAudio: audio?.load,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('swiping the picture turns the page once the curl lands', (
    tester,
  ) async {
    await pump(tester);

    // On the picture (left side), not the text panel.
    final gesture = await tester.startGesture(const Offset(400, 200));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-300, 0));
    await tester.pump();
    expect(bloc.state.currentPageIndex, 0, reason: 'not before release');
    expect(find.text('Text 1'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(bloc.state.currentPageIndex, 1);
    expect(find.text('Text 2'), findsOneWidget);
    expect(find.text('Halaman 2 dari 3'), findsOneWidget);
  });

  testWidgets('tapping next twice quickly turns exactly one page', (
    tester,
  ) async {
    await pump(tester);

    final next = find.byIcon(Icons.chevron_right_rounded);
    await tester.tap(next);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(next);
    await tester.pumpAndSettle();

    expect(bloc.state.currentPageIndex, 1);
  });

  testWidgets('a drag that starts on the text panel does not turn the page', (
    tester,
  ) async {
    await pump(tester);

    final start = tester.getCenter(find.text('Text 1'));
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-400, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(bloc.state.currentPageIndex, 0);
  });

  testWidgets('text panel can be hidden and shown again', (tester) async {
    await pump(tester);
    expect(find.text('Text 1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.fullscreen_rounded));
    await tester.pump();
    expect(find.text('Text 1'), findsNothing);
    // Navigation stays available with the panel hidden.
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.text('Test Story'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.notes_rounded));
    await tester.pump();
    expect(find.text('Text 1'), findsOneWidget);
  });

  testWidgets('audio button only shows when the page has a sound url', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Putar suara'), findsNothing);
    expect(find.text('Jeda suara'), findsNothing);
  });

  testWidgets('audio button shows when the page has a sound url', (
    tester,
  ) async {
    await pump(tester, audioUrl: 'https://example.com/p.mp3');
    expect(find.text('Putar suara'), findsOneWidget);
  });

  group('auto turn while the narration plays', () {
    const urls = ['https://x/1.mp3', 'https://x/2.mp3', 'https://x/3.mp3'];

    Future<_FakeAudio> start(
      WidgetTester tester, {
      List<String> pageAudio = urls,
    }) async {
      final audio = _FakeAudio();
      await pump(tester, pageAudio: pageAudio, audio: audio);
      await tester.tap(find.text('Putar suara'));
      await tester.pump();
      return audio;
    }

    Future<void> finishPage(WidgetTester tester, _FakeAudio audio) async {
      audio.finish();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    testWidgets('turns the page and reads the next one by itself', (
      tester,
    ) async {
      final audio = await start(tester);

      await finishPage(tester, audio);

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0], urls[1]]);
      expect(find.text('Jeda suara'), findsOneWidget);

      await finishPage(tester, audio);
      expect(bloc.state.currentPageIndex, 2);
      expect(audio.loaded, urls);
    });

    testWidgets('stops on the last page', (tester) async {
      final audio = await start(tester);
      await finishPage(tester, audio);
      await finishPage(tester, audio);

      await finishPage(tester, audio);

      expect(bloc.state.currentPageIndex, 2);
      expect(audio.loaded, urls);
      expect(find.text('Putar suara'), findsOneWidget);
    });

    testWidgets('turns to a page without narration and waits there', (
      tester,
    ) async {
      final audio = await start(tester, pageAudio: [urls[0], '', urls[2]]);

      await finishPage(tester, audio);
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0]]);
    });

    testWidgets('a paused narration does not turn the page', (tester) async {
      final audio = await start(tester);

      await tester.tap(find.text('Jeda suara'));
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 0);
      expect(audio.plays, 1);
    });

    testWidgets('turning the page by hand does not start the narration', (
      tester,
    ) async {
      final audio = await start(tester);

      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0]]);
      expect(find.text('Putar suara'), findsOneWidget);
    });

    testWidgets('turning by hand just after it ends turns only one page', (
      tester,
    ) async {
      final audio = await start(tester);

      audio.finish();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0]]);
    });
  });
}
