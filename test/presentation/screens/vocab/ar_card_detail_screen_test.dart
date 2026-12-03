import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:arunika_app/presentation/screens/vocab/ar_card_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockNavigatorObserver extends Mock implements NavigatorObserver {}

Widget _buildScreen(ArCardResponse card, {NavigatorObserver? observer}) {
  return MaterialApp(
    navigatorObservers: [if (observer != null) observer],
    home: ArCardDetailScreen(card: card),
  );
}

final _fullCard = ArCardResponse(
  id: 'test-1',
  title: 'Sapi',
  imageUrl: '',
  description: 'Sapi menghasilkan susu setiap hari.',
  audioUrl: 'https://example.com/sapi.mp3',
  fileUrl: 'https://example.com/sapi.glb',
  isUnlocked: true,
  emoji: '🐄',
);

final _noDescriptionCard = ArCardResponse(
  id: 'test-2',
  title: 'Harimau',
  imageUrl: '',
  description: '',
  audioUrl: '',
  fileUrl: 'https://example.com/harimau.glb',
  isUnlocked: true,
  emoji: '🐯',
);

void main() {
  testWidgets(
    'renders title, sound pill, Fakta Seru, description and AR button',
    (tester) async {
      await tester.pumpWidget(_buildScreen(_fullCard));

      expect(find.text('Kartu Koleksi'), findsOneWidget);
      expect(find.text('Kenalan yuk dengan...'), findsOneWidget);
      // Big name + the sound pill label.
      expect(find.text('Sapi'), findsNWidgets(2));
      expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
      expect(find.text('Fakta Seru!'), findsOneWidget);
      expect(find.text('Sapi menghasilkan susu setiap hari.'), findsOneWidget);
      expect(find.text('Hidupkan dengan AR'), findsOneWidget);
    },
  );

  testWidgets('hides the sound pill when the card has no sound url', (
    tester,
  ) async {
    await tester.pumpWidget(_buildScreen(_noDescriptionCard));

    expect(find.text('Harimau'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up_outlined), findsNothing);
  });

  testWidgets('shows placeholder text when description is empty', (
    tester,
  ) async {
    await tester.pumpWidget(_buildScreen(_noDescriptionCard));

    expect(
      find.text('Deskripsi belum tersedia untuk kartu ini.'),
      findsOneWidget,
    );
  });

  testWidgets('emoji placeholder is shown when imageUrl is empty', (
    tester,
  ) async {
    await tester.pumpWidget(_buildScreen(_fullCard));
    await tester.pump();

    expect(find.text('🐄'), findsOneWidget);
  });

  testWidgets('AR button triggers route push via navigator', (tester) async {
    final observer = MockNavigatorObserver();
    registerFallbackValue(
      MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    );

    await tester.pumpWidget(_buildScreen(_fullCard, observer: observer));

    await tester.ensureVisible(find.text('Hidupkan dengan AR'));
    await tester.tap(find.text('Hidupkan dengan AR'));
    await tester.pump();

    verify(
      () => observer.didPush(any(), any()),
    ).called(greaterThanOrEqualTo(1));
  });
}
