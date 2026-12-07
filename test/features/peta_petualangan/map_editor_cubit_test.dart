import 'dart:math';

import 'package:arunika_app/features/peta_petualangan/bloc/map_editor_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/path_simplify.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:arunika_app/features/peta_petualangan/domain/raster.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'ui_fakes.dart';

void main() {
  late PpDb db;
  late MapStore store;
  late MapSync sync;
  late FakeTts tts;
  late MapEditorCubit cubit;

  Future<void> open(MapDoc doc) async {
    await store.create(doc);
    cubit = MapEditorCubit(
      mapId: doc.mapId,
      store: store,
      sync: sync,
      packs: FakePacks(db),
      families: FakeFamilies(),
      tts: tts,
      random: Random(3),
    );
    await cubit.load();
  }

  setUp(() {
    db = memoryDb();
    final maps = localMaps(db);
    store = maps.store;
    sync = maps.sync;
    tts = FakeTts();
  });

  tearDown(() async {
    await cubit.close();
    await sync.flush();
    sync.dispose();
    await db.close();
  });

  List<MapItem> items([String? layer]) =>
      cubit.state.doc!.layer(layer ?? cubit.state.layerId)!.items;

  MapItem last() => items().last;

  void place(String component, int x, int y) {
    if (cubit.state.component != component) cubit.pick(component);
    cubit.tapCell(x, y);
  }

  test('loads the outside layer first, on the child\'s turn', () async {
    await open(templateDoc('rumah_halaman'));
    expect(cubit.state.layerId, 'luar');
    expect(cubit.state.turn, 'child');
    expect(cubit.state.tabs, MapEditorState.outsideTabs);
    cubit.setLayer('dalam');
    expect(cubit.state.tabs, MapEditorState.insideTabs);
    expect(cubit.state.tab, 'perabot');
  });

  test('a map that is not on the phone is reported missing', () async {
    cubit = MapEditorCubit(
      mapId: uuid(9),
      store: store,
      sync: sync,
      packs: FakePacks(db),
      families: FakeFamilies(),
      tts: tts,
    );
    await cubit.load();
    expect(cubit.state.missing, isTrue);
  });

  test('rename room keeps kind', () async {
    await open(templateDoc('rumah_halaman'));
    cubit.setLayer('dalam');
    final kitchen = cubit.state.layer!.rooms.firstWhere(
      (r) => r.kind == 'dapur',
    );
    cubit.renameRoom(kitchen.id, '  Pojok baca ');
    final renamed = cubit.state.layer!.rooms.firstWhere(
      (r) => r.id == kitchen.id,
    );
    expect(renamed.name, 'Pojok baca');
    expect(renamed.kind, 'dapur');

    cubit.renameRoom(kitchen.id, '   ');
    cubit.renameRoom(kitchen.id, 'x' * 25);
    expect(
      cubit.state.layer!.rooms.firstWhere((r) => r.id == kitchen.id).name,
      'Pojok baca',
    );
  });

  test('add layer creates door', () async {
    await open(templateDoc('halaman'));
    expect(cubit.state.doc!.twoLayers, isFalse);
    await cubit.addLayer();

    final doc = cubit.state.doc!;
    expect(doc.layers.map((l) => l.id), ['dalam', 'luar']);
    expect(doc.doors, hasLength(1));
    expect(doc.doors.single.endOn('dalam'), isNotNull);
    expect(doc.doors.single.endOn('luar'), isNotNull);
    final house = doc.layer('luar')!.items.firstWhere((i) => i.c == 'rumah');
    expect(house.links, doc.doors.single.id);
    expect(cubit.state.layerId, 'dalam');
    // A second call changes nothing.
    await cubit.addLayer();
    expect(cubit.state.doc!.layers, hasLength(2));
  });

  test('adds the outside to an inside-only map', () async {
    await open(templateDoc('dalam_rumah'));
    await cubit.addLayer();
    final doc = cubit.state.doc!;
    expect(doc.layers.map((l) => l.id), ['dalam', 'luar']);
    expect(doc.layer('luar')!.items.single.c, 'rumah');
    expect(cubit.state.layerId, 'luar');
  });

  test('new item gets current turn', () async {
    await open(templateDoc('halaman'));
    place('pohon', 0, 0);
    expect(last().by, 'child');
    // The turn passed to the parent.
    expect(cubit.state.turn, 'parent');
    place('pohon', 1, 0);
    expect(last().by, 'parent');
    cubit.setTurn('child');
    place('pohon', 2, 0);
    expect(last().by, 'child');
  });

  test('turn colours', () async {
    await open(templateDoc('halaman'));
    place('pohon', 0, 0);
    place('bunga', 1, 0);
    // Every piece remembers which turn drew it: the avatar colours (D2).
    final map = cubit.state.doc!;
    expect(
      {for (final i in map.layer('luar')!.items) i.by},
      containsAll(['child', 'parent']),
    );
    await sync.flush();
    final drawn = (await store.get(map.mapId))!.drawnBy;
    expect(drawn['child'], greaterThanOrEqualTo(1));
    expect(drawn['parent'], greaterThanOrEqualTo(1));
  });

  test('snap to nearest free cell', () async {
    await open(templateDoc('halaman'));
    // The template has a tree at (2,3): a tap on it goes to a neighbour.
    place('batu', 2, 3);
    expect(Point(last().x, last().y), const Point(1, 2));
    // A 2x2 house tapped at the corner is pulled inside the grid.
    place('rumah', 13, 17);
    final foot = Footprint.of(last(), cubit.state.pack!.components['rumah']);
    expect(foot.inGrid(14, 18), isTrue);
  });

  test('rotate swaps footprint', () async {
    await open(templateDoc('dalam_rumah'));
    place('sofa', 0, 4);
    final id = last().id;
    final meta = cubit.state.pack!.components['sofa']!;
    var foot = Footprint.of(last(), meta);
    expect((foot.w, foot.h), (2, 1));

    cubit.setTab('perabot');
    cubit.tapCell(0, 4);
    expect(cubit.state.selected, id);
    expect(cubit.state.canRotate, isTrue);
    cubit.rotate();
    foot = Footprint.of(items().firstWhere((i) => i.id == id), meta);
    expect((foot.w, foot.h), (1, 2));

    cubit.deleteSelected();
    expect(items().where((i) => i.id == id), isEmpty);
    expect(cubit.state.selected, isNull);
  });

  test('drag moves', () async {
    await open(templateDoc('halaman'));
    final tree = items().firstWhere((i) => i.c == 'pohon');
    cubit.dragStart();
    cubit.moveItem(tree.id, 5, 5);
    cubit.moveItem(tree.id, 6, 6);
    cubit.moveItem(tree.id, 99, 99); // outside the grid: ignored
    cubit.dragEnd();
    final moved = items().firstWhere((i) => i.id == tree.id);
    expect((moved.x, moved.y), (6, 6));
    // The whole drag is one step.
    cubit.undo();
    final back = items().firstWhere((i) => i.id == tree.id);
    expect((back.x, back.y), (2, 3));
    expect(cubit.state.canUndo, isFalse);
  });

  test('rdp simplify', () {
    final line = [for (var i = 0; i <= 10; i++) Point(i * 1.0, 0.1 * (i % 2))];
    expect(rdp(line, 0.6), [line.first, line.last]);
    final corner = [
      const Point(0.0, 0.0),
      const Point(5.0, 0.0),
      const Point(5.0, 5.0),
    ];
    expect(rdp(corner, 0.6), corner);
    // A long zigzag still fits the 30-point limit.
    final zigzag = [
      for (var i = 0; i < 200; i++) Point(i % 13 + 0.5, (i % 2) * 15 + 0.5),
    ];
    final cells = pathPoints(zigzag, 14, 18);
    expect(cells.length, lessThanOrEqualTo(30));
    expect(cells.every((c) => c.x < 14 && c.y < 18), isTrue);
  });

  test('connect snap within 1 cell', () async {
    await open(templateDoc('halaman'));
    cubit.setTab('jalur');
    cubit.pick('jalan_setapak');
    cubit.drawn([const Point(0.5, 0.5), const Point(6.5, 0.5)]);
    cubit.drawn([const Point(7.5, 1.5), const Point(7.5, 8.5)]);
    final paths = cubit.state.layer!.paths;
    expect(paths.last.pts.first, paths[paths.length - 2].pts.last);

    // Two cells away stays where it was drawn.
    expect(
      snapEnds([const Point(8, 0), const Point(8, 9)], [const Point(6, 0)]),
      [const Point(8, 0), const Point(8, 9)],
    );
  });

  test('undo 50 steps', () async {
    await open(templateDoc('halaman'));
    final before = items().length;
    for (var i = 0; i < 55; i++) {
      place('batu', i % 14, 14 + (i ~/ 14) % 4);
    }
    expect(items(), hasLength(before + 55));
    var undone = 0;
    while (cubit.state.canUndo) {
      cubit.undo();
      undone++;
    }
    expect(undone, MapEditorCubit.maxUndo);
    expect(items(), hasLength(before + 5));
  });

  test('last item highlighted', () async {
    await open(templateDoc('halaman'));
    place('pohon', 0, 0);
    final first = last().id;
    expect(cubit.state.highlight, first);
    place('bunga', 1, 0);
    expect(cubit.state.highlight, last().id);
    cubit.undo();
    expect(cubit.state.highlight, first);
  });

  test('colour stroke and undo', () async {
    await open(templateDoc('halaman'));
    cubit.toggleColouring();
    cubit.setBrush(color: 5, width: 3);
    final strokes = cubit.state.layer!.strokes.length;
    cubit.drawn([const Point(1.0, 1.0), const Point(3.0, 2.0)]);
    final stroke = cubit.state.layer!.strokes.last;
    expect((stroke.color, stroke.width, stroke.by), (5, 3, 'child'));
    expect(stroke.pts.first, const Point(4, 4));
    // Taps place nothing while colouring.
    final before = items().length;
    cubit.tapCell(0, 0);
    expect(items(), hasLength(before));
    cubit.undo();
    expect(cubit.state.layer!.strokes, hasLength(strokes));
  });

  test('speaks who goes next, warns near unsafe pieces', () async {
    await open(templateDoc('rumah_halaman'));
    place('pohon', 0, 0);
    expect(
      cubit.state.prompt,
      'Hebat, Hamiz menaruh pohon. Sekarang giliran Ayah!',
    );
    place('kolam', 0, 14);
    expect(
      cubit.state.prompt,
      'Ayah menaruh kolam. Sekarang giliran Hamiz!',
    );
    expect(
      cubit.state.toast,
      'Hati-hati: petunjuk tidak boleh diletakkan di dekat kolam.',
    );
    expect(tts.spoken, hasLength(2));
  });

  test('labels, house entry and autosave', () async {
    await open(templateDoc('rumah_halaman'));
    cubit.addLabel('Kebun Ibu');
    expect(cubit.state.layer!.labels.last.text, 'Kebun Ibu');
    expect(cubit.state.save, SaveState.saving);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(cubit.state.save, SaveState.saved);
    final stored = await store.get(mapId);
    expect(stored!.doc.layer('luar')!.labels.last.text, 'Kebun Ibu');

    cubit.tapCell(3, 4); // the house
    expect(cubit.state.layerId, 'dalam');
  });
}
