import 'package:arunika_app/core/parent_gate/server_parent_gate_screen.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_baru_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_gambar_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';

void main() {
  const size = Size(420, 1400);

  testWidgets('creates map with default name', (tester) async {
    final h = await ppHarness(tester, size: size);
    await pumpPp(tester, const PpBaruPage());
    String name() => tester
        .widget<TextField>(find.byKey(const ValueKey('pp-map-name')))
        .controller!
        .text;
    expect(name(), 'Rumah Hamiz');
    expect(find.text('Disarankan'), findsOneWidget);

    await tapAndSettle(
      tester,
      find.byKey(const ValueKey('pp-template-dalam_rumah')),
    );
    expect(name(), 'Apartemen Hamiz');
    await tapAndSettle(
      tester,
      find.byKey(const ValueKey('pp-template-rumah_halaman')),
    );
    await tapAndSettle(tester, find.text('Mulai menggambar bersama'));

    final maps = (await tester.runAsync(h.maps.all))!;
    expect(maps.single.doc.name, 'Rumah Hamiz');
    expect(maps.single.doc.template, 'rumah_halaman');
    expect(find.byType(PpGambarPage), findsOneWidget);
    await finishPp(tester);
  });

  test('default names per template', () {
    expect(PpBaruPage.defaultName('halaman', 'Hamiz'), 'Taman dekat rumah');
    expect(PpBaruPage.defaultName('sekolah', 'Hamiz'), 'TK Hamiz');
    expect(PpBaruPage.defaultName('rumah_halaman', 'x' * 60), hasLength(40));
  });

  testWidgets('Sekolah locked', (tester) async {
    final h = await ppHarness(tester, size: size, gatePassed: false);
    await pumpPp(tester, const PpBaruPage());
    final card = find.byKey(const ValueKey('pp-template-sekolah'));
    expect(
      find.descendant(of: card, matching: find.byIcon(Icons.lock_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Minta Ayah atau Ibu')),
      findsOneWidget,
    );

    // The gate stands between a child and any price.
    await tapAndSettle(tester, card);
    expect(find.byType(ServerParentGateScreen), findsOneWidget);
    expect(find.text('HALAMAN PREMIUM'), findsNothing);
    expect((await tester.runAsync(h.maps.all))!, isEmpty);
    await finishPp(tester);
  });

  testWidgets('a parent past the gate reaches Premium', (tester) async {
    await ppHarness(tester, size: size);
    await pumpPp(tester, const PpBaruPage());
    await tapAndSettle(
      tester,
      find.byKey(const ValueKey('pp-template-sekolah')),
    );
    expect(find.text('HALAMAN PREMIUM'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('a third free map is not offered', (tester) async {
    final h = await ppHarness(tester, size: size);
    await tester.runAsync(() async {
      for (var i = 1; i <= 2; i++) {
        await h.maps.create(templateDoc('halaman', id: uuid(i)));
      }
    });
    await pumpPp(tester, const PpBaruPage());
    expect(find.text('Peta gratis sudah penuh (2 peta).'), findsOneWidget);
    expect(find.text('Mulai menggambar bersama'), findsNothing);
    await finishPp(tester);
  });

  testWidgets('the server decides which templates are locked', (tester) async {
    await ppHarness(
      tester,
      size: size,
      server: FakeServer(
        (c) => Reply.data([
          {
            'id': 'halaman',
            'layers': ['luar'],
            'locked': true,
          },
        ]),
      ),
    );
    await pumpPp(tester, const PpBaruPage());
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('pp-template-halaman')),
        matching: find.byIcon(Icons.lock_rounded),
      ),
      findsOneWidget,
    );
    await finishPp(tester);
  });
}
