import 'dart:async';

import 'package:arunika_app/data/models/response/dongeng_page.dart';
import 'package:arunika_app/data/models/response/dongeng_response.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockPlayer extends Mock implements AudioPlayer {}

/// A player whose state the test drives by hand.
class _FakeAudio {
  final player = _MockPlayer();
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final loaded = <String>[];
  int plays = 0;

  /// The speed the player is set to, and the one each play started at.
  double speed = 1;
  final playedAt = <double>[];

  final positions = StreamController<Duration>.broadcast(sync: true);
  final durations = StreamController<Duration?>.broadcast(sync: true);
  final seeks = <Duration>[];
  ProcessingState processing = ProcessingState.ready;

  _FakeAudio() {
    when(() => player.playerStateStream).thenAnswer((_) => states.stream);
    when(() => player.processingState).thenAnswer((_) => processing);
    when(() => player.positionStream).thenAnswer((_) => positions.stream);
    when(() => player.durationStream).thenAnswer((_) => durations.stream);
    when(() => player.seek(any())).thenAnswer((i) async {
      seeks.add(i.positionalArguments.single as Duration);
      processing = ProcessingState.ready;
    });
    when(() => player.setSpeed(any())).thenAnswer((i) async {
      speed = i.positionalArguments.single as double;
    });
    when(() => player.play()).thenAnswer((_) async {
      plays++;
      playedAt.add(speed);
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
  void finish() {
    processing = ProcessingState.completed;
    states.add(PlayerState(true, ProcessingState.completed));
  }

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

  setUpAll(() => registerFallbackValue(Duration.zero));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final play = find.byIcon(Icons.play_arrow_rounded);
  final pause = find.byIcon(Icons.pause_rounded);
  final next = find.byIcon(Icons.skip_next_outlined);
  Finder level(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell));
  bool chosen(WidgetTester tester, String label) => tester
      .widget<Semantics>(
        find.ancestor(of: level(label), matching: find.byType(Semantics)).first,
      )
      .properties
      .selected!;

  Future<void> pump(
    WidgetTester tester, {
    String audioUrl = '',
    List<String>? pageAudio,
    _FakeAudio? audio,
    Size size = const Size(900, 420),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final story = _story(audioUrl: audioUrl, pageAudio: pageAudio);
    bloc = DongengDetailBloc(dongeng: story);
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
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
    expect(next, findsOneWidget);
    expect(find.text('Test Story'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.notes_rounded));
    await tester.pump();
    expect(find.text('Text 1'), findsOneWidget);
  });

  testWidgets('audio button only shows when the page has a sound url', (
    tester,
  ) async {
    await pump(tester);
    expect(play, findsNothing);
    expect(pause, findsNothing);
    expect(find.byType(Slider), findsNothing);
    // The page can still be turned.
    expect(next, findsOneWidget);
  });

  testWidgets('audio button shows when the page has a sound url', (
    tester,
  ) async {
    await pump(tester, audioUrl: 'https://example.com/p.mp3');
    expect(play, findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
  });

  group('auto turn while the narration plays', () {
    const urls = ['https://x/1.mp3', 'https://x/2.mp3', 'https://x/3.mp3'];

    Future<_FakeAudio> start(
      WidgetTester tester, {
      List<String> pageAudio = urls,
    }) async {
      final audio = _FakeAudio();
      await pump(tester, pageAudio: pageAudio, audio: audio);
      await tester.tap(play);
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
      expect(pause, findsOneWidget);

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
      expect(play, findsOneWidget);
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

      await tester.tap(pause);
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 0);
      expect(audio.plays, 1);
    });

    testWidgets('turning the page by hand does not start the narration', (
      tester,
    ) async {
      final audio = await start(tester);

      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0]]);
      expect(play, findsOneWidget);
    });

    testWidgets('turning by hand just after it ends turns only one page', (
      tester,
    ) async {
      final audio = await start(tester);

      audio.finish();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 1);
      expect(audio.loaded, [urls[0]]);
    });
  });

  group('narration speed', () {
    const urls = ['https://x/1.mp3', 'https://x/2.mp3', 'https://x/3.mp3'];
    const key = 'dongeng_narration_speed';
    const labels = ['0,75×', '1×', '1,25×'];

    Future<_FakeAudio> open(WidgetTester tester) async {
      final audio = _FakeAudio();
      await pump(tester, pageAudio: urls, audio: audio);
      return audio;
    }

    testWidgets('offers three levels and starts at 1x', (tester) async {
      final audio = await open(tester);
      for (final label in labels) {
        expect(find.text(label), findsOneWidget);
        expect(chosen(tester, label), label == '1×');
      }

      await tester.tap(play);
      await tester.pump();

      expect(audio.playedAt, [1.0]);
    });

    testWidgets('a tap picks that level for narration already playing', (
      tester,
    ) async {
      final audio = await open(tester);
      await tester.tap(play);
      await tester.pump();

      for (final (label, rate) in [('0,75×', 0.75), ('1,25×', 1.25)]) {
        await tester.tap(level(label));
        await tester.pump();
        expect(audio.speed, rate);
        expect(chosen(tester, label), isTrue);
        expect(chosen(tester, '1×'), isFalse);
      }
      expect(audio.plays, 1, reason: 'not restarted');
      expect(audio.loaded, [urls[0]]);
      expect(pause, findsOneWidget);
    });

    testWidgets('keeps the level on a page that starts by itself', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({key: 'pelan'});
      final audio = await open(tester);
      await tester.tap(play);
      await tester.pump();

      audio.finish();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(audio.playedAt, [0.75, 0.75]);
    });

    testWidgets('remembers the choice for the next story', (tester) async {
      await open(tester);
      await tester.tap(level('1,25×'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester);

      expect(chosen(tester, '1,25×'), isTrue);
    });

    testWidgets('stays available with the text hidden', (tester) async {
      await open(tester);

      await tester.tap(find.byIcon(Icons.fullscreen_rounded));
      await tester.pump();

      expect(find.text('1×'), findsOneWidget);
    });

    testWidgets('is not shown on a page without audio', (tester) async {
      await pump(tester);

      expect(find.bySemanticsLabel(RegExp('^Kecepatan suara')), findsNothing);
    });

    testWidgets('each control is at least 44 px', (tester) async {
      await open(tester);

      for (final finder in [
        for (final label in labels) level(label),
        find.ancestor(of: play, matching: find.byType(InkWell)),
        find.ancestor(of: next, matching: find.byType(InkWell)),
      ]) {
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    for (final size in [const Size(640, 360), const Size(844, 390)]) {
      testWidgets('fits a $size landscape phone with 140% text', (
        tester,
      ) async {
        await pump(
          tester,
          pageAudio: urls,
          audio: _FakeAudio(),
          size: size,
          textScale: 1.4,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.fullscreen_rounded));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('speed-button')));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('1,25×'), findsOneWidget);
      });
    }
  });

  group('seek bar', () {
    const urls = ['https://x/1.mp3', 'https://x/2.mp3', 'https://x/3.mp3'];

    Future<_FakeAudio> playing(WidgetTester tester) async {
      final audio = _FakeAudio();
      await pump(tester, pageAudio: urls, audio: audio);
      await tester.tap(play);
      await tester.pump();
      audio.durations.add(const Duration(seconds: 12));
      audio.positions.add(const Duration(seconds: 4));
      await tester.pump();
      return audio;
    }

    testWidgets('shows how far the narration is', (tester) async {
      await playing(tester);

      expect(find.text('0:04'), findsOneWidget);
      expect(find.text('0:12'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 4000);
    });

    testWidgets('counts the time it takes at the chosen speed', (tester) async {
      await playing(tester);

      await tester.tap(level('0,75×'));
      await tester.pump();

      expect(find.text('0:05'), findsOneWidget);
      expect(find.text('0:16'), findsOneWidget);
    });

    testWidgets('jumps to where the reader drags it', (tester) async {
      final audio = await playing(tester);

      await tester.tap(find.byType(Slider)); // the middle
      await tester.pump();

      expect(audio.seeks, hasLength(1));
      expect(audio.seeks.single.inSeconds, inInclusiveRange(5, 7));
      expect(audio.plays, 1);
    });

    testWidgets('going back after the end waits for play', (tester) async {
      final audio = await playing(tester);
      audio.finish();

      await tester.tap(find.byType(Slider));
      await tester.pump(const Duration(seconds: 5));

      expect(bloc.state.currentPageIndex, 0, reason: 'auto turn cancelled');
      verify(() => audio.player.pause()).called(1);
      expect(play, findsOneWidget);
    });

    testWidgets('starts empty again on the next page', (tester) async {
      await playing(tester);

      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(find.text('0:04'), findsNothing);
      expect(find.text('0:12'), findsNothing);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    });
  });

  group('full screen', () {
    const urls = ['https://x/1.mp3', 'https://x/2.mp3', 'https://x/3.mp3'];
    final speedButton = find.byKey(const ValueKey('speed-button'));
    final speedMenu = find.byKey(const ValueKey('speed-menu'));
    final progressLine = find.byKey(const ValueKey('narration-progress-line'));
    final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
    Finder inMenu(String label) =>
        find.descendant(of: speedMenu, matching: find.text(label));
    Finder inButton(String label) =>
        find.descendant(of: speedButton, matching: find.text(label));
    // On the picture, clear of every control.
    const picture = Offset(450, 180);

    Future<_FakeAudio> fullScreen(
      WidgetTester tester, {
      List<String> pageAudio = urls,
    }) async {
      final audio = _FakeAudio();
      await pump(tester, pageAudio: pageAudio, audio: audio);
      await tester.tap(find.byIcon(Icons.fullscreen_rounded));
      await tester.pump();
      return audio;
    }

    Future<void> tapPicture(WidgetTester tester) async {
      await tester.tapAt(picture);
      await tester.pumpAndSettle();
    }

    testWidgets('opens with the controls over the picture', (tester) async {
      await fullScreen(tester);

      expect(back, findsOneWidget);
      expect(find.text('Test Story'), findsOneWidget);
      expect(find.byIcon(Icons.notes_rounded), findsOneWidget);
      expect(play, findsOneWidget);
      expect(next, findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(inButton('1×'), findsOneWidget);
      expect(speedMenu, findsNothing);
      expect(progressLine, findsNothing);
    });

    testWidgets('a tap on the picture hides the controls, another brings '
        'them back', (tester) async {
      await fullScreen(tester);

      await tapPicture(tester);
      for (final control in [back, play, next, speedButton]) {
        expect(control, findsNothing);
      }
      expect(find.text('Test Story'), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(progressLine, findsOneWidget);
      expect(find.bySemanticsLabel('Tampilkan kontrol'), findsOneWidget);

      await tapPicture(tester);
      expect(play, findsOneWidget);
      expect(find.text('Test Story'), findsOneWidget);
      expect(progressLine, findsNothing);
    });

    testWidgets('with the controls hidden, a line shows how far the '
        'narration is', (tester) async {
      final audio = await fullScreen(tester);
      await tester.tap(play);
      await tester.pump();
      audio.durations.add(const Duration(seconds: 12));
      audio.positions.add(const Duration(seconds: 3));

      await tapPicture(tester);

      final filled = tester.widget<FractionallySizedBox>(
        find.descendant(
          of: progressLine,
          matching: find.byType(FractionallySizedBox),
        ),
      );
      expect(filled.widthFactor, 0.25);
    });

    testWidgets('swiping still turns the page and leaves the controls hidden', (
      tester,
    ) async {
      await fullScreen(tester);
      await tapPicture(tester);

      await tester.dragFrom(const Offset(700, 200), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(bloc.state.currentPageIndex, 1);
      expect(play, findsNothing);
    });

    testWidgets('the speed button opens the three levels', (tester) async {
      await fullScreen(tester);

      await tester.tap(speedButton);
      await tester.pump();

      for (final (title, label) in [
        ('Pelan', '0,75×'),
        ('Biasa', '1×'),
        ('Cepat', '1,25×'),
      ]) {
        expect(inMenu(title), findsOneWidget);
        expect(inMenu(label), findsOneWidget);
      }
      expect(chosen(tester, 'Biasa'), isTrue);
      expect(chosen(tester, 'Pelan'), isFalse);
    });

    testWidgets('choosing a level plays at it and closes the menu', (
      tester,
    ) async {
      final audio = await fullScreen(tester);
      await tester.tap(play);
      await tester.pump();

      await tester.tap(speedButton);
      await tester.pump();
      await tester.tap(inMenu('Pelan'));
      await tester.pump();

      expect(audio.speed, 0.75);
      expect(audio.plays, 1, reason: 'not restarted');
      expect(speedMenu, findsNothing);
      expect(inButton('0,75×'), findsOneWidget);
    });

    testWidgets('a tap outside the menu only closes it', (tester) async {
      await fullScreen(tester);
      await tester.tap(speedButton);
      await tester.pump();

      await tapPicture(tester);

      expect(speedMenu, findsNothing);
      expect(play, findsOneWidget);
    });

    testWidgets('turning the page closes the menu', (tester) async {
      await fullScreen(tester);
      await tester.tap(speedButton);
      await tester.pump();

      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(bloc.state.currentPageIndex, 1);
      expect(speedMenu, findsNothing);
    });

    testWidgets('the seek bar moves the narration', (tester) async {
      final audio = await fullScreen(tester);
      await tester.tap(play);
      await tester.pump();
      audio.durations.add(const Duration(seconds: 12));
      await tester.pump();

      await tester.tap(find.byType(Slider));
      await tester.pump();

      expect(audio.seeks, hasLength(1));
    });

    testWidgets('a page without audio only has the page buttons', (
      tester,
    ) async {
      await fullScreen(tester, pageAudio: ['', '', '']);

      expect(next, findsOneWidget);
      expect(play, findsNothing);
      expect(speedButton, findsNothing);
      expect(find.byType(Slider), findsNothing);

      await tapPicture(tester);
      expect(next, findsNothing);
      expect(progressLine, findsNothing);
    });

    testWidgets('each control is at least 44 px', (tester) async {
      await fullScreen(tester);
      await tester.tap(speedButton);
      await tester.pump();

      for (final finder in [
        speedButton,
        find.ancestor(of: play, matching: find.byType(InkWell)),
        find.ancestor(of: next, matching: find.byType(InkWell)),
        find.ancestor(of: back, matching: find.byType(InkWell)),
        for (final title in ['Pelan', 'Biasa', 'Cepat'])
          find.ancestor(of: inMenu(title), matching: find.byType(InkWell)),
      ]) {
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('hides the system bars until the text comes back', (
      tester,
    ) async {
      final modes = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
            modes.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await fullScreen(tester);
      expect(modes.last, '${SystemUiMode.immersiveSticky}');

      await tester.tap(find.byIcon(Icons.notes_rounded));
      await tester.pump();
      expect(modes.last, '${SystemUiMode.edgeToEdge}');
    });
  });
}
