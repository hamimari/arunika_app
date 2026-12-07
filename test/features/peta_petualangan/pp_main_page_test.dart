import 'dart:io';

import 'package:arunika_app/features/peta_petualangan/render/map_canvas.dart';
import 'package:arunika_app/features/peta_petualangan/render/tilt_view.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'play_setup.dart';
import 'ready_hunt.dart';

const _banner =
    'Petunjuk berikutnya di luar rumah! Keluar lewat pintu depan bersama Ayah atau Ibu.';

void main() {
  Future<PpHarness> open(WidgetTester tester) async {
    final h = await playPhone(tester);
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    return h;
  }

  String layer(WidgetTester tester) =>
      tester.widget<MapCanvas>(find.byType(MapCanvas).last).layerId;

  Matrix4 tilt(WidgetTester tester) => tester
      .widget<Transform>(find.byKey(const ValueKey('pp-tilt')))
      .transform;

  testWidgets('layer label and auto switch', (tester) async {
    await open(tester);
    expect(find.text('⌂ Di dalam rumah'), findsOneWidget);
    expect(layer(tester), 'dalam');
    await findClue(tester);
    await findClue(tester);
    expect(find.text('✿ Di halaman'), findsOneWidget);
    expect(layer(tester), 'luar');
    await finishPp(tester);
  });

  testWidgets('door banner text', (tester) async {
    await open(tester);
    await findClue(tester);
    expect(find.byKey(const ValueKey('pp-door-banner')), findsNothing);
    await findClue(tester);
    expect(find.text(_banner), findsOneWidget);
    // It passes on by itself, and the next clue repeats the door line.
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.text(_banner), findsNothing);
    expect(
      find.text('Sekarang keluar lewat pintu depan! Cari yang harum'),
      findsOneWidget,
    );
    await finishPp(tester);
  });

  testWidgets('Dengar plays voice', (tester) async {
    final hunt = readyHunt();
    final h = await playPhone(
      tester,
      hunt: hunt.copyWith(
        clues: [
          hunt.clues.first.copyWith(hasVoice: true),
          ...hunt.clues.skip(1),
        ],
      ),
    );
    File('${h.media.path}/$huntId/${uuid(1)}.v0.aac')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1]);
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    await tapAndSettle(tester, find.text('Dengar'));
    expect(h.audio.played.single, endsWith('${uuid(1)}.v0.aac'));
    expect(h.tts.spoken, isEmpty);
    await finishPp(tester);
  });

  testWidgets('Bantuan gambar 160 px', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('pp-help-art')), findsNothing);
    await tapAndSettle(tester, find.text('Bantuan gambar'));
    expect(
      tester.getSize(find.byKey(const ValueKey('pp-help-art'))),
      const Size(160, 160),
    );
    await finishPp(tester);
  });

  testWidgets('text ≥ 20 sp', (tester) async {
    await open(tester);
    final clue = tester.widget<Text>(
      find.byKey(const ValueKey('pp-clue-body')),
    );
    expect(clue.data, 'Tempat kamu tidur');
    expect(clue.style!.fontSize, greaterThanOrEqualTo(20));
    await finishPp(tester);
  });

  testWidgets('no "salah" text', (tester) async {
    await open(tester);
    void check() => expect(
      find.textContaining(RegExp('salah', caseSensitive: false)),
      findsNothing,
    );
    check();
    await tapAndSettle(tester, find.text('Ketemu!'));
    check();
    await tapAndSettle(tester, find.text('Belum'));
    check();
    // The same clue again, with no scolding.
    expect(find.text('Tempat kamu tidur'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('3D toggle', (tester) async {
    await open(tester);
    expect(tilt(tester), Matrix4.identity());
    await tapAndSettle(tester, find.text('Dunia 3D'));
    expect(tilt(tester).storage, TiltView.matrix().storage);
    await tapAndSettle(tester, find.text('2D Peta'));
    expect(tilt(tester), Matrix4.identity());
    await finishPp(tester);
  });

  testWidgets('3D toggle keeps inputs', (tester) async {
    await open(tester);
    await tapAndSettle(tester, find.text('Bantuan gambar'));
    await tapAndSettle(tester, find.text('Dunia 3D'));
    expect(find.byKey(const ValueKey('pp-help-art')), findsOneWidget);
    await findClue(tester);
    expect(find.text('1 dari 4 ditemukan'), findsOneWidget);
    expect(tilt(tester).storage, TiltView.matrix().storage);
    await finishPp(tester);
  });

  testWidgets('"2 dari 4 ditemukan"', (tester) async {
    await open(tester);
    expect(find.text('0 dari 4 ditemukan'), findsOneWidget);
    await findClue(tester);
    await findClue(tester);
    expect(find.text('2 dari 4 ditemukan'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.5,
    );
    await finishPp(tester);
  });

  testWidgets('plays offline', (tester) async {
    final h = await playPhone(tester);
    h.server.offline = true;
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    await findClue(tester);
    await findClue(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-door-banner')));
    await findClue(tester);
    expect(find.text('Petunjuk terakhir: harta karun!'), findsOneWidget);
    await findClue(tester);
    expect(find.text('Harta karun ketemu!'), findsOneWidget);
    expect(find.textContaining('harta ke-1'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('a hunt waiting for a moved pin cannot start', (tester) async {
    await playPhone(tester, hunt: readyHunt(status: 'needs_review'));
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    expect(find.textContaining('belum bisa dimainkan'), findsOneWidget);
    await finishPp(tester);
  });
}
