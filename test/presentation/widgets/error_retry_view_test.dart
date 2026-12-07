import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: body),
        // A small phone with 140% text must not overflow.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
      ),
    );
  }

  testWidgets('as a page: title, hint, retry and a way back', (tester) async {
    var retries = 0;
    var closes = 0;
    await pump(
      tester,
      ErrorRetryView(
        message: 'Angka belum bisa dimuat.',
        onRetry: () => retries++,
        onClose: () => closes++,
        closeLabel: 'Kembali ke menu',
      ),
    );
    expect(find.text('Angka belum bisa dimuat.'), findsOneWidget);
    expect(
      find.text('Periksa koneksi internetmu, lalu coba lagi.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Coba lagi'));
    await tester.tap(find.text('Kembali ke menu'));
    expect((retries, closes), (1, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('inside a list, under a header, with no way back', (
    tester,
  ) async {
    await pump(
      tester,
      ListView(
        children: [
          const Text('Header'),
          ErrorRetryView(message: 'Huruf belum bisa dimuat.', onRetry: () {}),
        ],
      ),
    );
    expect(find.text('Header'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Kembali'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
