import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/presentation/screens/nature/nature_audio.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_gate_screens.dart';
import 'package:arunika_app/presentation/screens/nature/nature_journal_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_journal_screen.dart';
import 'package:arunika_app/presentation/screens/nature/nature_result_screen.dart';
import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_nature_api.dart';

/// Records what was played, in order, without touching an audio device.
class FakeNatureAudio implements NatureAudio {
  final List<String> played = [];
  bool fail = false;

  @override
  bool get playing => false;

  @override
  Future<bool> play(String url) async {
    if (url.isEmpty) return false;
    played.add(url);
    return !fail;
  }

  @override
  Future<void> prefetch(String url) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

Widget wrap(Widget child, {NatureCubit? cubit}) => MaterialApp(
  home: cubit == null
      ? child
      : BlocProvider<NatureCubit>.value(value: cubit, child: child),
);

NatureCubit stubCubit(FakeNatureApi api) => NatureCubit(
  repository: NatureRepository(api),
  childId: 'c1',
  largestFaceArea: (_, {int? width, int? height}) async => 0,
  labelPhoto: (_) async => const {},
);

void main() {
  group('NatureResultScreen', () {
    testWidgets('reads the warning before anything else', (tester) async {
      final audio = FakeNatureAudio();
      final answer = NatureAnswer.fromJson(
        FakeNatureApi.defaultAnswer(level: NatureSafety.noTouch),
      );
      final api = FakeNatureApi();
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(answer: answer, onAgain: () {}, audio: audio),
          cubit: stubCubit(api),
        ),
      );
      await tester.pumpAndSettle();

      // The dangerous answer plays its warning and stops there: the name does
      // not talk over it.
      expect(audio.played, ['https://cdn.test/safety.mp3']);
      expect(find.byKey(const Key('nature-safety-message')), findsOneWidget);
      expect(find.byKey(const Key('nature-first-aid')), findsOneWidget);
    });

    testWidgets('a safe answer goes on to say the name', (tester) async {
      final audio = FakeNatureAudio();
      final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(answer: answer, onAgain: () {}, audio: audio),
          cubit: stubCubit(FakeNatureApi()),
        ),
      );
      await tester.pumpAndSettle();

      expect(audio.played, [
        'https://cdn.test/safety.mp3',
        'https://cdn.test/name.mp3',
      ]);
    });

    testWidgets('a fact with no recording has no play button', (tester) async {
      final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(
            answer: answer,
            onAgain: () {},
            audio: FakeNatureAudio(),
          ),
          cubit: stubCubit(FakeNatureApi()),
        ),
      );
      await tester.pumpAndSettle();

      // Two facts, one of them without a recording.
      expect(find.text('Kelopaknya lima'), findsOneWidget);
      expect(find.text('Lebah suka bunganya'), findsOneWidget);
      expect(
        find.byKey(Key('nature-fact-play-${'Kelopaknya lima'.hashCode}')),
        findsOneWidget,
      );
      expect(
        find.byKey(Key('nature-fact-play-${'Lebah suka bunganya'.hashCode}')),
        findsNothing,
      );
    });

    testWidgets('the Pl@ntNet credit is shown when their answer was used', (
      tester,
    ) async {
      final answer = NatureAnswer.fromJson(
        FakeNatureApi.defaultAnswer(plantNetCredit: true),
      );
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(
            answer: answer,
            onAgain: () {},
            audio: FakeNatureAudio(),
          ),
          cubit: stubCubit(FakeNatureApi()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nature-plantnet-credit')), findsOneWidget);
    });

    testWidgets('an uncertain answer offers the other options', (tester) async {
      final api = FakeNatureApi();
      final cubit = stubCubit(api);
      final answer = NatureAnswer.fromJson(
        FakeNatureApi.defaultAnswer(
          options: [
            {'species_id': 'sp-2', 'name': 'Bunga Sepatu'},
          ],
        ),
      );
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(
            answer: answer,
            onAgain: () {},
            audio: FakeNatureAudio(),
          ),
          cubit: cubit,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bukan ini?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('nature-option-sp-2')));
      await tester.pumpAndSettle();
      expect(api.calls, contains('pick:sp-2'));
    });

    testWidgets('a saved find that matches a card says "sungguhan"', (
      tester,
    ) async {
      final api = FakeNatureApi(
        saveResult: {
          ...FakeNatureApi.defaultSaveResult(),
          'card_match': {
            'ar_card_id': 'card-1',
            'title': 'Harimau',
            'owned': false,
            'new_find': true,
          },
        },
      );
      final cubit = stubCubit(api);
      final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());
      await tester.pumpWidget(
        wrap(
          NatureResultScreen(
            answer: answer,
            onAgain: () {},
            audio: FakeNatureAudio(),
          ),
          cubit: cubit,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nature-save')));
      await tester.pumpAndSettle();

      expect(find.text('Kamu menemukan Harimau sungguhan!'), findsOneWidget);
      // The celebration never turns into a shop.
      expect(find.textContaining('Beli'), findsNothing);
      expect(find.textContaining('Rp'), findsNothing);
    });
  });

  group('gate screens', () {
    testWidgets('the locked preview asks for a grown-up, not for money', (
      tester,
    ) async {
      var asked = false;
      await tester.pumpWidget(
        wrap(NatureLockedPreview(onAskGrownUp: () => asked = true)),
      );

      expect(find.text('Minta Ayah atau Ibu'), findsOneWidget);
      // Nothing about prices or buying is put in front of the child.
      expect(find.textContaining('Rp'), findsNothing);
      expect(find.textContaining('Beli'), findsNothing);
      await tester.tap(find.byKey(const Key('nature-ask-grown-up')));
      expect(asked, isTrue);
    });

    testWidgets('the terms cannot be accepted without ticking the box', (
      tester,
    ) async {
      var accepted = false;
      await tester.pumpWidget(
        wrap(
          NatureTermsScreen(
            termsVersion: '2026-12-01',
            onAccept: () => accepted = true,
            onCancel: () {},
          ),
        ),
      );

      final button = tester.widget<FilledButton>(
        find.byKey(const Key('nature-terms-accept')),
      );
      expect(button.onPressed, isNull);

      await tester.tap(find.byKey(const Key('nature-terms-agree')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('nature-terms-accept')));
      expect(accepted, isTrue);
    });

    testWidgets('the terms say Tanya Alam is not a safety tool', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          NatureTermsScreen(
            termsVersion: '2026-12-01',
            onAccept: () {},
            onCancel: () {},
          ),
        ),
      );
      expect(find.byKey(const Key('nature-terms-not-safety')), findsOneWidget);
    });

    testWidgets('a changed version says so', (tester) async {
      await tester.pumpWidget(
        wrap(
          NatureTermsScreen(
            termsVersion: '2027-01-01',
            reAccept: true,
            onAccept: () {},
            onCancel: () {},
          ),
        ),
      );
      expect(find.byKey(const Key('nature-terms-changed')), findsOneWidget);
    });

    testWidgets('a refused photo explains itself without blaming the child', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(NatureRefusedScreen(reason: RefusalReason.face, onRetake: () {})),
      );
      final message = tester
          .widget<Text>(find.byKey(const Key('nature-refused-message')))
          .data!;
      expect(message, contains('tumbuhan dan hewan'));
      // It does not tell a child how to get a face past the check.
      expect(message.toLowerCase(), isNot(contains('wajah')));
    });

    testWidgets('the quota screen sells nothing', (tester) async {
      await tester.pumpWidget(
        wrap(NatureQuotaScreen(dailyLimit: 30, onJournal: () {})),
      );
      expect(find.byKey(const Key('nature-quota-message')), findsOneWidget);
      expect(find.textContaining('Beli'), findsNothing);
    });
  });

  group('NatureJournalScreen', () {
    testWidgets('shows the level, the finds and a claimable mission', (
      tester,
    ) async {
      final api = FakeNatureApi();
      final cubit = NatureJournalCubit(
        repository: NatureRepository(api),
        childId: 'c1',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: cubit,
            child: NatureJournalScreen(onCapture: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journal-level')), findsOneWidget);
      expect(find.text('Bunga Mawar'), findsOneWidget);
      expect(find.byKey(const Key('mission-claim-m1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mission-claim-m1')));
      await tester.pumpAndSettle();
      expect(api.calls, contains('claim:m1'));
    });

    testWidgets('an empty journal invites the child outside', (tester) async {
      final api = FakeNatureApi(
        journal: {...FakeNatureApi.defaultJournal(), 'entries': []},
      );
      final cubit = NatureJournalCubit(
        repository: NatureRepository(api),
        childId: 'c1',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: cubit,
            child: NatureJournalScreen(onCapture: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journal-empty')), findsOneWidget);
    });
  });
}
