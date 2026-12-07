import 'package:arunika_app/core/parent_gate/server_parent_gate_screen.dart';
import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_buat_hunt_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'hunt_server.dart';
import 'ready_hunt.dart';

void main() {
  const size = Size(420, 2600);

  Future<(PpHarness, HuntServer)> open(
    WidgetTester tester, {
    Hunt? existing,
    bool gatePassed = true,
  }) async {
    final backend = HuntServer()..hunt = existing?.toJson();
    final h = await ppHarness(
      tester,
      server: backend.server,
      size: size,
      premium: true,
      gatePassed: gatePassed,
    );
    await tester.runAsync(h.addMap);
    await pumpPp(
      tester,
      PpBuatHuntPage(mapId: mapId, huntId: existing?.id),
    );
    return (h, backend);
  }

  FilledButton button(WidgetTester tester, String label) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

  testWidgets('gate before editor', (tester) async {
    final (h, backend) = await open(tester, gatePassed: false);
    expect(find.byType(ServerParentGateScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('pp-map')), findsNothing);
    expect(backend.server.calls, isEmpty);

    await tester.enterText(find.byType(TextField), '84');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    if (find.byType(ServerParentGateScreen).evaluate().isNotEmpty) {
      await tapAndSettle(tester, find.byType(FilledButton).first);
    }
    expect(find.byKey(const ValueKey('pp-map')), findsOneWidget);
    expect(h.gateApi.challenges, 1);
    final create = backend.server.calls.firstWhere((c) => c.method == 'POST');
    expect(create.headers['X-Parent-Gate'], 'gate');
    await finishPp(tester);
  });

  testWidgets('ready disabled until 4 ticks', (tester) async {
    final (_, backend) = await open(tester);
    await tapMapCell(tester, 2, 14);
    expect(find.text('DALAM · RUANG KELUARGA'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('pp-clue-text')),
      'Dekat tempat duduk',
    );
    await settle(tester);
    expect(button(tester, 'Centang semua dulu').onPressed, isNull);

    for (var i = 0; i < 3; i++) {
      await tapAndSettle(tester, find.byKey(ValueKey('pp-check-$i')));
      expect(button(tester, 'Centang semua dulu').onPressed, isNull);
    }
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-check-3')));
    expect(button(tester, 'Siap dimainkan').onPressed, isNotNull);

    await tapAndSettle(tester, find.text('Siap dimainkan'));
    expect(find.text('Perburuan siap dimainkan!'), findsOneWidget);
    expect(find.text('Bagikan'), findsOneWidget);
    expect(backend.server.lines.last, isNot(contains('/shares')));
    await finishPp(tester);
  });

  testWidgets('Pindahkan titik ini', (tester) async {
    final hunt = readyHunt(status: 'needs_review');
    await open(
      tester,
      existing: hunt.copyWith(
        clues: [
          hunt.clues[0],
          hunt.clues[1].copyWith(needsMove: true),
          ...hunt.clues.skip(2),
        ],
      ),
    );
    expect(find.text('Pindahkan titik ini'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('pp-clue-2')),
        matching: find.text('Pindahkan titik ini'),
      ),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Pindahkan titik ini'));
    expect(find.text('Ketuk tempat baru untuk titik 2.'), findsOneWidget);
    await tapMapCell(tester, 3, 14);
    expect(find.text('Pindahkan titik ini'), findsNothing);
    await finishPp(tester);
  });

  testWidgets('a pin near the stove is refused with the reason', (tester) async {
    await open(tester);
    await tapMapCell(tester, 12, 2);
    expect(
      find.text('Dekat kompor: petunjuk tidak boleh di sini.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pp-clue-1')), findsNothing);
    await finishPp(tester);
  });

  testWidgets('record, listen, remove and save a draft', (tester) async {
    final (h, backend) = await open(tester);
    await tapMapCell(tester, 2, 1);
    expect(find.text('Teka-teki 1'), findsOneWidget);
    await tapAndSettle(tester, find.text('Teka-teki 2'));
    await tapAndSettle(tester, find.text('Dengar'));
    expect(h.tts.spoken, ['Teka-teki 2']);

    await tapAndSettle(tester, find.text('Rekam suara Ayah atau Ibu'));
    expect(h.recorder.starts, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('Berhenti · 0:0'), findsOneWidget);
    await tapAndSettle(tester, find.textContaining('Berhenti'));
    await settle(tester, 40); // the upload and the new copy on disk
    expect(h.recorder.stops, 1);
    expect(find.text('Hapus rekaman'), findsOneWidget);
    await tapAndSettle(tester, find.text('Hapus rekaman'));
    await settle(tester, 40);
    expect(find.text('Hapus rekaman'), findsNothing);

    await tapAndSettle(tester, find.text('Simpan draf'));
    expect(find.text('Tersimpan.'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Hapus titik 1'));
    expect(find.byKey(const ValueKey('pp-clue-1')), findsNothing);
    expect(backend.server.lines.where((l) => l.startsWith('PUT')), isNotEmpty);
    await finishPp(tester);
  });

  testWidgets('a conflicting edit asks which copy to keep', (tester) async {
    final (_, backend) = await open(tester);
    await tapMapCell(tester, 2, 14);
    final server = Hunt.fromJson(backend.hunt!).copyWith(
      title: 'Dari HP lain',
      rev: 8,
    );
    backend.override = (c) => c.method == 'PUT'
        ? Reply.error(409, 'REV_CONFLICT', {'server': server.toJson()})
        : null;
    await tapAndSettle(tester, find.text('Simpan draf'));
    expect(
      find.text('Perburuan ini diubah di HP lain. Pakai versi terbaru?'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Pakai terbaru'));
    expect(find.byKey(const ValueKey('pp-clue-1')), findsNothing);
    await finishPp(tester);
  });

  testWidgets('a locked idea leads to Premium, behind the gate', (tester) async {
    final backend = HuntServer()
      ..ideas.add({
        'id': uuid(802),
        'name': 'Petualangan hutan',
        'steps': <Object>[],
        'locked': true,
      });
    final h = await ppHarness(tester, server: backend.server, size: size);
    await tester.runAsync(h.addMap);
    await pumpPp(tester, const PpBuatHuntPage(mapId: mapId));
    await tapAndSettle(tester, find.text('Petualangan hutan'));
    expect(find.text('HALAMAN PREMIUM'), findsOneWidget);
    await finishPp(tester);
  });
}
