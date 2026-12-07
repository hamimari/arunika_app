import 'package:arunika_app/features/peta_petualangan/ui/pp_beranda_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'play_setup.dart';
import 'ready_hunt.dart';
import 'received_server.dart';

void main() {
  testWidgets('a received hunt can only be played (R5.8)', (tester) async {
    final backend = ReceivedServer();
    final h = await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 900),
    );
    await tester.runAsync(
      () => h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt())),
    );
    await pumpPp(tester, const PpBerandaPage());
    await settle(tester, 30);

    final tile = find.byKey(const ValueKey('received-$shareId'));
    await tester.scrollUntilVisible(tile, 200);
    // No edit, share, copy or delete next to it, and none of the family's
    // own lists contain it.
    for (final label in ['Ubah', 'Bagikan', 'Buat perburuan', 'Ajak teman']) {
      expect(find.textContaining(label), findsNothing, reason: label);
    }
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(await tester.runAsync(() => h.maps.all()), isEmpty);
    expect(await tester.runAsync(() => h.hunts.list()), isEmpty);

    await tapAndSettle(tester, tile);
    await settle(tester, 30);
    expect(find.text('Tempat kamu tidur'), findsOneWidget);
    await findClue(tester);
    await findClue(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-door-banner')));
    await findClue(tester);
    await findClue(tester);
    expect(find.text('Harta karun ketemu!'), findsOneWidget);
    expect(find.textContaining('Gantian'), findsNothing);
    expect(find.text('Ajak teman main'), findsNothing);
    // Plays go to the share, never to hunt or map routes.
    expect(backend.server.lines, contains('POST /pp/shares/$shareId/plays'));
    expect(
      backend.server.lines.where(
        (l) => l.contains('/pp/hunts') || l.startsWith('PUT '),
      ),
      isEmpty,
    );
    await finishPp(tester);
  });
}
