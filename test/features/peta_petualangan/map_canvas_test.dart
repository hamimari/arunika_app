import 'dart:math';

import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:arunika_app/features/peta_petualangan/render/layer_painter.dart';
import 'package:arunika_app/features/peta_petualangan/render/map_canvas.dart';
import 'package:arunika_app/features/peta_petualangan/render/svg_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'fakes.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  final pack = bundledPack();
  final doc = templateDoc('rumah_halaman');

  SvgCache cache() => SvgCache(pack, loader: (_) => throw StateError('grey'));

  Widget canvas(
    String layer, {
    List<MapPin> pins = const [],
    List<Point<int>> found = const [],
    Point<int>? avatar,
    Set<Point<int>> hatched = const {},
    void Function(int, int)? onTapCell,
    void Function(List<Offset>)? onDrawn,
    void Function(MapItem, int, int)? onMoveItem,
    void Function(MapItem)? onEnter,
    bool drawing = false,
  }) => MaterialApp(
    home: Scaffold(
      body: MapCanvas(
        doc: doc,
        layerId: layer,
        pack: pack.components,
        svg: cache(),
        pins: pins,
        found: found,
        avatar: avatar,
        hatched: hatched,
        onTapCell: onTapCell,
        onDrawn: onDrawn,
        drawing: drawing,
        onMoveItem: onMoveItem,
        onEnter: onEnter,
      ),
    ),
  );

  Offset cellAt(WidgetTester tester, num x, num y) {
    final rect = tester.getRect(find.byKey(const ValueKey('pp-map')));
    final size = rect.width / doc.cols;
    return rect.topLeft + Offset((x + 0.5) * size, (y + 0.5) * size);
  }

  testWidgets('door label on inside layer', (tester) async {
    await tester.pumpWidget(canvas('dalam'));
    expect(find.text('Pintu depan → halaman'), findsOneWidget);
    await tester.pumpWidget(canvas('luar'));
    expect(find.text('Pintu depan → halaman'), findsNothing);
  });

  testWidgets('only the active layer is built', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(canvas('luar'));
    expect(find.bySemanticsLabel(RegExp('^Kolam,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Kompor,')), findsNothing);
    await tester.pumpWidget(canvas('dalam'));
    expect(find.bySemanticsLabel(RegExp('^Kompor, Dapur')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Kolam,')), findsNothing);
    semantics.dispose();
  });

  testWidgets('play mode receives no hidden pins', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      canvas('dalam', found: const [Point(2, 2)], avatar: const Point(2, 2)),
    );
    final overlay = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<OverlayPainter>()
        .single;
    expect(overlay.pins, isEmpty);
    expect(overlay.found, const [Point(2, 2)]);
    expect(find.bySemanticsLabel(RegExp('Titik')), findsNothing);
    expect(find.bySemanticsLabel('Sudah ditemukan 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the editor sees its numbered pins and hatching', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      canvas(
        'dalam',
        pins: const [MapPin(x: 2, y: 3, label: '1', selected: true)],
        hatched: unsafeCells(doc, doc.layer('dalam')!, pack.components),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('^Titik 1, Kamar')), findsOneWidget);
    semantics.dispose();
  });

  test('items lower on the map are painted last', () {
    const layer = MapLayer(
      id: 'dalam',
      items: [
        MapItem(id: 'low', c: 'sofa', x: 0, y: 9),
        MapItem(id: 'tall', c: 'kasur', x: 0, y: 0),
        MapItem(id: 'mid', c: 'kompor', x: 3, y: 1),
        MapItem(id: 'mid2', c: 'kompor', x: 4, y: 1),
      ],
    );
    // Bottom edges: kasur 2, kompor 2, kompor 2, sofa 10; ties keep order.
    expect(depthOrder(layer, pack.components).map((i) => i.id), [
      'tall',
      'mid',
      'mid2',
      'low',
    ]);
  });

  test('unsafe cells surround the stove but not the far side', () {
    final cells = unsafeCells(doc, doc.layer('dalam')!, pack.components);
    expect(cells, contains(const Point(11, 1)));
    expect(cells, contains(const Point(12, 2)));
    expect(cells, isNot(contains(const Point(2, 14))));
  });

  testWidgets('tap, drag, draw and enter report grid cells', (tester) async {
    final taps = <(int, int)>[];
    final moves = <String>[];
    await tester.pumpWidget(
      canvas(
        'luar',
        onTapCell: (x, y) => taps.add((x, y)),
        onMoveItem: (item, x, y) => moves.add('${item.c} $x,$y'),
      ),
    );
    await tester.tapAt(cellAt(tester, 1, 1));
    expect(taps, [(1, 1)]);

    final gesture = await tester.startGesture(cellAt(tester, 6, 7));
    await gesture.moveTo(cellAt(tester, 6, 9));
    await gesture.moveTo(cellAt(tester, 6, 11));
    await gesture.up();
    expect(moves.last, 'bunga 6,11');

    List<Offset>? drawn;
    await tester.pumpWidget(
      canvas('luar', drawing: true, onDrawn: (p) => drawn = p),
    );
    final pen = await tester.startGesture(cellAt(tester, 1, 1));
    await pen.moveTo(cellAt(tester, 4, 1));
    await pen.moveTo(cellAt(tester, 8, 1));
    await pen.up();
    await tester.pump();
    expect(drawn!.length, greaterThan(1));
    expect(drawn!.last.dx, closeTo(8.5, 0.1));

    var entered = '';
    await tester.pumpWidget(canvas('luar', onEnter: (i) => entered = i.c));
    await tester.tap(find.text('Masuk'));
    expect(entered, 'rumah');
  });

  testWidgets('rasterised layers draw the same overlays', (tester) async {
    PpRender.rasterLayers = true;
    addTearDown(() => PpRender.rasterLayers = false);
    await tester.pumpWidget(canvas('dalam'));
    expect(find.byType(RawImage), findsOneWidget);
    expect(find.text('Dapur'), findsOneWidget);
  });
}
