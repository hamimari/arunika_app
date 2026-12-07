import 'dart:math';

import 'package:arunika_app/features/peta_petualangan/render/layer_painter.dart';
import 'package:arunika_app/features/peta_petualangan/render/map_canvas.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_gambar_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';

void main() {
  Future<PpHarness> open(WidgetTester tester) async {
    final h = await ppHarness(tester);
    await tester.runAsync(h.addMap);
    await pumpPp(tester, const PpGambarPage(mapId: mapId));
    return h;
  }

  String layer(WidgetTester tester) =>
      tester.widget<MapCanvas>(find.byType(MapCanvas).last).layerId;

  Finder component(String id) => find.byKey(ValueKey('pp-component-$id'));

  Future<void> choose(WidgetTester tester, String tab, String id) async {
    await tapAndSettle(tester, find.byKey(ValueKey('pp-tab-$tab')));
    await tester.scrollUntilVisible(
      component(id),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(tester, component(id));
  }

  testWidgets('layer switch shows counts', (tester) async {
    await open(tester);
    expect(find.text('Luar rumah 4'), findsOneWidget);
    expect(find.text('Dalam rumah 4'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('pp-layer-dalam')));
    expect(layer(tester), 'dalam');
    await choose(tester, 'perabot', 'meja_makan');
    await tapMapCell(tester, 2, 14);
    expect(find.text('Dalam rumah 5'), findsOneWidget);
    expect(find.text('Luar rumah 4'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('tapping house opens inside layer', (tester) async {
    await open(tester);
    expect(layer(tester), 'luar');
    expect(find.text('Masuk'), findsOneWidget);
    await tapMapCell(tester, 3, 4);
    expect(layer(tester), 'dalam');
    await finishPp(tester);
  });

  testWidgets('prompt text after placement', (tester) async {
    final h = await open(tester);
    expect(find.byKey(const ValueKey('pp-prompt')), findsNothing);
    await choose(tester, 'gambar', 'pohon');
    await tapMapCell(tester, 1, 15);
    expect(
      find.text('Hebat, Hamiz menaruh pohon. Sekarang giliran Ayah!'),
      findsOneWidget,
    );
    await tapMapCell(tester, 3, 15);
    expect(
      find.text('Ayah menaruh pohon. Sekarang giliran Hamiz!'),
      findsOneWidget,
    );
    expect(h.tts.spoken, hasLength(2));
    // Autosaved within a second.
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final stored = (await tester.runAsync(() => h.maps.get(mapId)))!;
    expect(stored.doc.layer('luar')!.items, hasLength(6));
    await finishPp(tester);
  });

  testWidgets('tabs per layer and component filtering', (tester) async {
    await open(tester);
    for (final tab in ['stiker', 'gambar', 'jalur', 'penanda']) {
      expect(find.byKey(ValueKey('pp-tab-$tab')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('pp-tab-perabot')), findsNothing);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-tab-gambar')));
    expect(component('pohon'), findsOneWidget);
    expect(component('sofa'), findsNothing);
    expect(component('jalan_raya'), findsNothing);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-tab-jalur')));
    expect(component('jalan_setapak'), findsOneWidget);
    expect(component('pohon'), findsNothing);

    await tapAndSettle(tester, find.byKey(const ValueKey('pp-layer-dalam')));
    for (final tab in ['perabot', 'mainan', 'ruangan', 'penanda']) {
      expect(find.byKey(ValueKey('pp-tab-$tab')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('pp-tab-jalur')), findsNothing);
    expect(component('kasur'), findsOneWidget);
    expect(component('pohon'), findsNothing);
    // Only library pieces, labels and colouring: no way to import a picture.
    expect(find.byIcon(Icons.add_photo_alternate_rounded), findsNothing);
    expect(find.byIcon(Icons.image_rounded), findsNothing);
    await finishPp(tester);
  });

  testWidgets('unsafe placement shows hatching and toast', (tester) async {
    await open(tester);
    Set<Point<int>> hatched() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<OverlayPainter>()
        .last
        .hatched;
    expect(hatched(), isNot(contains(const Point(2, 15))));
    final before = hatched().length;

    await choose(tester, 'gambar', 'kolam');
    await tapMapCell(tester, 2, 15);
    expect(hatched().length, greaterThan(before));
    expect(
      find.text('Hati-hati: petunjuk tidak boleh diletakkan di dekat kolam.'),
      findsOneWidget,
    );
    await finishPp(tester);
  });

  testWidgets('rooms and places can be named', (tester) async {
    final h = await open(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-tab-penanda')));
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-add-label')));
    await tester.enterText(
      find.byKey(const ValueKey('pp-name-field')),
      'Kebun Ibu',
    );
    await tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Kebun Ibu'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('pp-layer-dalam')));
    await tapAndSettle(tester, find.text('Dapur'));
    await tester.enterText(
      find.byKey(const ValueKey('pp-name-field')),
      'Pojok baca',
    );
    await tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Pojok baca'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final doc = (await tester.runAsync(() => h.maps.get(mapId)))!.doc;
    expect(
      doc.layer('dalam')!.rooms.firstWhere((r) => r.name == 'Pojok baca').kind,
      'dapur',
    );
    await finishPp(tester);
  });

  testWidgets('select, rotate, delete, colour and undo', (tester) async {
    await open(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-layer-dalam')));
    await tapMapCell(tester, 3, 10); // the sofa
    expect(find.byTooltip('Putar'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Putar'));
    await tapAndSettle(tester, find.byTooltip('Hapus'));
    expect(find.text('Dalam rumah 3'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Urungkan'));
    expect(find.text('Dalam rumah 4'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Mewarnai'));
    await tapAndSettle(
      tester,
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Warna 2',
      ),
    );
    await tester.scrollUntilVisible(
      find.byTooltip('Kuas ukuran 3'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(tester, find.byTooltip('Kuas ukuran 3'));
    await finishPp(tester);
  });

  testWidgets('adds the missing layer and leads to the hunt', (tester) async {
    final h = await ppHarness(tester, gatePassed: false);
    await tester.runAsync(() => h.addMap('halaman'));
    await pumpPp(tester, const PpGambarPage(mapId: mapId));
    await tapAndSettle(tester, find.text('Tambah dalam rumah'));
    expect(layer(tester), 'dalam');
    expect(find.byKey(const ValueKey('pp-layer-luar')), findsOneWidget);

    await tapAndSettle(
      tester,
      find.text('Selesai menggambar? Buat perburuan →'),
    );
    expect(h.gateApi.challenges, 1, reason: 'the hunt editor asks the gate');
    await finishPp(tester);
  });

  testWidgets('a map deleted elsewhere says so', (tester) async {
    await ppHarness(tester);
    await pumpPp(tester, const PpGambarPage(mapId: mapId));
    expect(find.text('Peta ini sudah tidak ada.'), findsOneWidget);
    await finishPp(tester);
  });
}
