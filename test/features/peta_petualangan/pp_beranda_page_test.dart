import 'package:arunika_app/features/peta_petualangan/data/trophy_sink.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_baru_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_beranda_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_gabung_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_gambar_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'ready_hunt.dart';
import 'received_server.dart';

void main() {
  const size = Size(420, 2000);

  Future<PpHarness> open(
    WidgetTester tester, {
    bool sharing = true,
    bool offline = true,
    FakeServer? server,
    Future<void> Function(PpHarness h)? seed,
  }) async {
    final h = await ppHarness(
      tester,
      server: server,
      sharing: sharing,
      size: size,
    );
    h.server.offline = offline;
    if (seed != null) await tester.runAsync(() => seed(h));
    await pumpPp(tester, const PpBerandaPage());
    await settle(tester, 20);
    return h;
  }

  Future<void> family(PpHarness h) async {
    await h.addMap();
    await h.hunts.put(readyHunt());
    await locator<TrophySink>().add(
      PpTrophy(
        playId: uuid(60),
        title: 'Harta lama',
        finishedAt: DateTime(2026, 12, 1),
      ),
    );
  }

  testWidgets('no maps yet: drawing a new one is the main action', (
    tester,
  ) async {
    await open(tester);
    expect(
      find.widgetWithText(FilledButton, 'Gambar peta baru'),
      findsOneWidget,
    );
    expect(find.text('SIAP DIMAINKAN'), findsNothing);
    expect(find.text('Belum ada. Yuk mulai berburu!'), findsOneWidget);
    await tapAndSettle(tester, find.text('Gambar peta baru'));
    expect(find.byType(PpBaruPage), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('ready hunt, maps with who drew, and trophies', (tester) async {
    await open(tester, seed: family);
    expect(find.text('SIAP DIMAINKAN'), findsOneWidget);
    expect(find.text('dibuat Ayah · dalam & luar'), findsOneWidget);
    expect(
      find.text('2 titik di dalam · 2 titik di halaman · sekitar 8 menit'),
      findsOneWidget,
    );
    expect(find.text('Rumah Hamiz'), findsOneWidget);
    expect(find.text('Harta lama'), findsOneWidget);
    expect(find.text('1/12'), findsOneWidget);

    await tapAndSettle(tester, find.text('Mulai berburu'));
    expect(find.byType(PpMainPage), findsOneWidget);
    await tester.pageBack();
    await settle(tester, 30);
    await tapAndSettle(tester, find.text('Rumah Hamiz'));
    expect(find.byType(PpGambarPage), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('sharing hidden when flag off', (tester) async {
    await open(
      tester,
      sharing: false,
      offline: false,
      server: ReceivedServer().server,
      seed: (h) async {
        await h.shares.save(
          shareId,
          DateTime.utc(2099),
          snapshotOf(readyHunt()),
        );
      },
    );
    expect(find.text('Main bareng teman'), findsNothing);
    expect(find.text('Gabung'), findsNothing);
    expect(find.byKey(const ValueKey('received-$shareId')), findsNothing);
    await finishPp(tester);
  });

  testWidgets('sharing on shows the code entry and invitations', (
    tester,
  ) async {
    final backend = ReceivedServer()..status = 'invited';
    await open(tester, offline: false, server: backend.server);
    expect(find.text('Main bareng teman'), findsOneWidget);
    expect(find.text('Kiriman dari hamiz'), findsOneWidget);

    await tapAndSettle(tester, find.text('Terima'));
    await settle(tester, 30);
    final accept = backend.server.calls.firstWhere(
      (c) => c.path.endsWith('/accept'),
    );
    expect(accept.headers['X-Parent-Gate'], isNotNull);

    await tapAndSettle(tester, find.text('Gabung'));
    expect(find.byType(PpGabungPage), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('deleting a map asks first and passes the gate', (tester) async {
    final h = await open(
      tester,
      offline: false,
      server: ReceivedServer().server,
      seed: family,
    );
    await tapAndSettle(tester, find.byTooltip('Hapus peta Rumah Hamiz'));
    expect(find.text('Hapus Rumah Hamiz?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Batal'));
    expect(find.text('Rumah Hamiz'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Hapus peta Rumah Hamiz'));
    await tapAndSettle(tester, find.text('Hapus'));
    await settle(tester, 30);
    expect(find.text('Rumah Hamiz'), findsNothing);
    expect(await tester.runAsync(h.maps.all), isEmpty);
    expect(h.server.lines, contains('DELETE /pp/maps/$mapId'));
    await finishPp(tester);
  });

  testWidgets('a hunt with a pin to move is flagged', (tester) async {
    await open(
      tester,
      seed: (h) async {
        await h.addMap();
        await h.hunts.put(readyHunt(status: 'needs_review'));
      },
    );
    expect(find.text('Pindahkan titik · Rumah Hamiz'), findsOneWidget);
    expect(find.text('SIAP DIMAINKAN'), findsNothing);
    await finishPp(tester);
  });
}
