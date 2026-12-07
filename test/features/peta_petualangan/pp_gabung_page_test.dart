import 'package:arunika_app/features/peta_petualangan/ui/pp_gabung_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'received_server.dart';

void main() {
  testWidgets('code, preview, family name, waiting, approved', (tester) async {
    final backend = ReceivedServer()..status = 'requested';
    await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 1400),
    );
    await pumpPp(tester, const PpGabungPage());
    FilledButton join() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Gabung'),
    );
    for (final d in '48291'.split('')) {
      await tapAndSettle(tester, find.byKey(ValueKey('pp-key-$d')));
    }
    expect(join().onPressed, isNull);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-key-3')));
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-key-Hapus')));
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-key-3')));
    expect(
      tester.getSize(find.byKey(const ValueKey('pp-key-1'))).height,
      greaterThanOrEqualTo(44),
    );
    await tapAndSettle(tester, find.text('Gabung'));

    expect(find.text('Harta Karun di Rumah'), findsOneWidget);
    expect(find.textContaining('4 petunjuk'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('pp-family-label')),
      'Keluarga Nadia',
    );
    await tapAndSettle(tester, find.text('Minta izin ke orang tua hamiz'));
    expect(find.text('Menunggu persetujuan…'), findsOneWidget);
    final sent = backend.server.calls.firstWhere(
      (c) => c.path == '/pp/shares/join',
    );
    expect(sent.json['family_label'], 'Keluarga Nadia');

    backend.status = 'approved';
    await tapAndSettle(tester, find.text('Periksa lagi'));
    await settle(tester, 40);
    expect(find.textContaining('Disetujui!'), findsOneWidget);
    await tapAndSettle(tester, find.text('Mulai berburu'));
    await settle(tester, 30);
    expect(find.byType(PpMainPage), findsOneWidget);
    expect(find.text('Tempat kamu tidur'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('a declined family is told kindly', (tester) async {
    final backend = ReceivedServer()..status = 'declined';
    await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 1400),
    );
    await pumpPp(tester, const PpGabungPage());
    for (final d in '482913'.split('')) {
      await tapAndSettle(tester, find.byKey(ValueKey('pp-key-$d')));
    }
    await tapAndSettle(tester, find.text('Gabung'));
    await tapAndSettle(tester, find.text('Minta izin ke orang tua hamiz'));
    await tapAndSettle(tester, find.text('Periksa lagi'));
    expect(find.textContaining('Belum disetujui'), findsOneWidget);
    await finishPp(tester);
  });
}
