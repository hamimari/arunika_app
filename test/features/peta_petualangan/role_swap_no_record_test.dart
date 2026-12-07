import 'package:arunika_app/features/peta_petualangan/ui/pp_buat_hunt_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'hunt_server.dart';

void main() {
  testWidgets('a child hiding the treasure is never recorded', (tester) async {
    final backend = HuntServer();
    final h = await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 2600),
    );
    await tester.runAsync(h.addMap);
    await pumpPp(
      tester,
      const PpBuatHuntPage(mapId: mapId, roleSwap: true),
    );
    final create = backend.server.calls.firstWhere((c) => c.method == 'POST');
    expect(create.json['created_by'], 'child');

    await tapMapCell(tester, 2, 14);
    expect(find.byKey(const ValueKey('pp-clue-text')), findsOneWidget);
    expect(find.text('Rekam suara Ayah atau Ibu'), findsNothing);
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
    expect(h.recorder.starts, 0);

    // The checklist stays closed until a parent passes the gate again.
    final box = tester.widget<CheckboxListTile>(
      find.byKey(const ValueKey('pp-check-0')),
    );
    expect(box.onChanged, isNull);
    expect(h.gateApi.challenges, 0);
    await tapAndSettle(tester, find.text('Ayah atau Ibu: periksa dulu'));
    expect(h.gateApi.challenges, 1);
    await finishPp(tester);
  });
}
