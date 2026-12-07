import 'package:arunika_app/presentation/screens/widgets/feedback_sound.dart';
import 'package:arunika_app/presentation/screens/widgets/learning_feedback_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int played;
  late int retried;
  late void Function() original;
  late void Function() originalRetry;

  setUp(() {
    played = 0;
    retried = 0;
    original = FeedbackSound.playSuccess;
    originalRetry = FeedbackSound.playRetry;
    FeedbackSound.playSuccess = () => played++;
    FeedbackSound.playRetry = () => retried++;
  });
  tearDown(() {
    FeedbackSound.playSuccess = original;
    FeedbackSound.playRetry = originalRetry;
  });

  Future<void> open(WidgetTester tester, LearningFeedbackKind kind) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => LearningFeedbackDialog.show(
              context,
              LearningFeedbackDialog(
                kind: kind,
                title: 'Hebat',
                subtitle: 'ok',
                primary: FeedbackAction('Lanjut', () {}),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
  }

  testWidgets('the success pop-up plays the chime once', (tester) async {
    await open(tester, LearningFeedbackKind.success);
    expect(played, 1);
  });

  testWidgets('the retry pop-up plays the boing, not the chime', (
    tester,
  ) async {
    await open(tester, LearningFeedbackKind.retry);
    expect(played, 0);
    expect(retried, 1);
  });

  test('the chime is the marimba file on the media domain', () {
    expect(
      feedbackSuccessSoundUrl,
      'https://media.haloarunika.com/sounds/correct_1_marimba_lompat.mp3',
    );
  });

  test('the boing is the failed file on the media domain', () {
    expect(
      feedbackRetrySoundUrl,
      'https://media.haloarunika.com/sounds/failed_2_boing_lucu.mp3',
    );
  });
}
