import 'package:arunika_app/presentation/widgets/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpToast(
    WidgetTester tester,
    String message, {
    ToastKind? kind,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => kind == null
                  ? showAppToast(context, message)
                  : showAppToast(context, message, kind: kind),
              child: Text('go $message'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.textContaining('go '));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows the message in the colours of its kind', (tester) async {
    for (final kind in ToastKind.values) {
      await pumpToast(tester, 'Pesan ${kind.name}', kind: kind);

      expect(find.text('Pesan ${kind.name}'), findsOneWidget);
      final bar = tester.widget<SnackBar>(
        find.byKey(ValueKey('toast-${kind.name}')),
      );
      expect(bar.backgroundColor, kind.background);
      expect(bar.behavior, SnackBarBehavior.floating);
      final text = tester.widget<Text>(find.text('Pesan ${kind.name}'));
      expect(text.style?.color, kind.foreground);
    }
  });

  testWidgets('is a success by default', (tester) async {
    await pumpToast(tester, 'Tersimpan');

    expect(find.byKey(const ValueKey('toast-success')), findsOneWidget);
  });

  testWidgets('goes away by itself', (tester) async {
    await pumpToast(tester, 'Sebentar');
    expect(find.text('Sebentar'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('Sebentar'), findsNothing);
  });

  testWidgets('a new toast replaces the one showing', (tester) async {
    await pumpToast(tester, 'Satu');

    final context = tester.element(find.textContaining('go '));
    showAppToast(context, 'Dua', kind: ToastKind.error);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Dua'), findsOneWidget);
    expect(find.text('Satu'), findsNothing);
  });
}
