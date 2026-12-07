import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'ready_hunt.dart';

/// A phone with the map and a ready hunt on it, and a server that accepts
/// every play call.
Future<PpHarness> playPhone(
  WidgetTester tester, {
  Hunt? hunt,
  FakeServer? server,
  bool sharing = true,
}) async {
  final h = await ppHarness(
    tester,
    server: server ?? FakeServer((_) => Reply.data({})),
    sharing: sharing,
  );
  await tester.runAsync(() async {
    await h.addMap();
    await h.hunts.put(hunt ?? readyHunt());
  });
  return h;
}

Future<void> findClue(WidgetTester tester) async {
  final treasure = find.text('Buka harta!');
  await tapAndSettle(
    tester,
    treasure.evaluate().isEmpty ? find.text('Ketemu!') : treasure,
  );
  await tapAndSettle(tester, find.text('Benar!'));
}
