import 'package:arunika_app/features/peta_petualangan/bloc/play_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_harta_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'hunt_server.dart';
import 'play_setup.dart';
import 'ui_fakes.dart';

const _result = PlayResult(
  title: 'Harta Karun di Rumah',
  clues: 3,
  minutes: 12,
  trophyNumber: 2,
);

void main() {
  const swap = 'Gantian: Hamiz sembunyikan untuk Ayah';

  testWidgets('buttons and sticker', (tester) async {
    await ppHarness(tester);
    var replays = 0;
    await pumpPp(
      tester,
      PpHartaPage(
        result: _result,
        family: freeFamily,
        mapId: mapId,
        huntId: huntId,
        onReplay: () => replays++,
      ),
    );
    expect(find.text('Harta karun ketemu!'), findsOneWidget);
    expect(
      find.text('Hamiz menemukan 3 petunjuk dalam 12 menit'),
      findsOneWidget,
    );
    expect(find.text('Stiker Pemburu Harta'), findsOneWidget);
    expect(find.textContaining('harta ke-2'), findsOneWidget);
    expect(find.text(swap), findsOneWidget);
    expect(find.text('Ajak teman main'), findsOneWidget);
    await tapAndSettle(tester, find.text('Main lagi'));
    expect(replays, 1);
    await finishPp(tester);
  });

  testWidgets('sharing off hides the invitation', (tester) async {
    await ppHarness(tester, sharing: false);
    await pumpPp(
      tester,
      PpHartaPage(
        result: _result,
        family: freeFamily,
        mapId: mapId,
        huntId: huntId,
        onReplay: () {},
      ),
    );
    expect(find.text('Ajak teman main'), findsNothing);
    await finishPp(tester);
  });

  testWidgets('a received hunt offers only another round', (tester) async {
    await ppHarness(tester);
    await pumpPp(
      tester,
      PpHartaPage(result: _result, family: freeFamily, onReplay: () {}),
    );
    expect(find.text('Main lagi'), findsOneWidget);
    expect(find.text(swap), findsNothing);
    expect(find.text('Ajak teman main'), findsNothing);
    await finishPp(tester);
  });

  testWidgets('Gantian opens a new hunt for the child behind the gate', (
    tester,
  ) async {
    final backend = HuntServer();
    final h = await ppHarness(
      tester,
      server: backend.server,
      gatePassed: false,
    );
    await tester.runAsync(h.addMap);
    await pumpPp(
      tester,
      PpHartaPage(
        result: _result,
        family: freeFamily,
        mapId: mapId,
        onReplay: () {},
      ),
    );
    await tapAndSettle(tester, find.text(swap));
    expect(h.gateApi.challenges, 1);
    expect(backend.server.calls, isEmpty);
    await tester.enterText(find.byType(TextField), '84');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    if (backend.server.calls.isEmpty) {
      await tapAndSettle(tester, find.byType(FilledButton).first);
    }
    final create = backend.server.calls.firstWhere((c) => c.method == 'POST');
    expect(create.json['created_by'], 'child');
    await finishPp(tester);
  });

  testWidgets('Main lagi starts the hunt from the first clue', (tester) async {
    await playPhone(tester);
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    await findClue(tester);
    await findClue(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-door-banner')));
    await findClue(tester);
    await findClue(tester);
    await tapAndSettle(tester, find.text('Main lagi'));
    expect(find.text('0 dari 4 ditemukan'), findsOneWidget);
    await finishPp(tester);
  });
}
