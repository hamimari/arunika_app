import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/map_store.dart';
import '../data/map_sync.dart';
import '../data/pack_cache.dart';
import '../data/pp_family.dart';
import '../data/pp_media_io.dart';
import '../domain/component.dart';
import '../domain/map_doc.dart';
import '../domain/raster.dart';
import '../ui/pp_strings.dart';
import 'path_simplify.dart';

enum SaveState { saved, saving, offline }

class MapEditorState {
  final bool loading;

  /// The map is not on this phone (deleted elsewhere).
  final bool missing;
  final MapDoc? doc;
  final PpPack? pack;
  final PpFamily family;
  final String layerId;

  /// `child` or `parent`: whose turn the switch shows.
  final String turn;
  final String tab;

  /// The component chosen in the palette, waiting for a tap on the map.
  final String? component;

  /// The item tapped on the map, for rotate and delete.
  final String? selected;

  /// The last placed item.
  final String? highlight;
  final bool colouring;
  final int color;
  final int brush;
  final String? prompt;

  /// A short warning; [toastId] changes each time it should show again.
  final String? toast;
  final int toastId;
  final SaveState save;
  final bool canUndo;

  const MapEditorState({
    this.loading = true,
    this.missing = false,
    this.doc,
    this.pack,
    this.family = const PpFamily(),
    this.layerId = 'luar',
    this.turn = 'child',
    this.tab = 'stiker',
    this.component,
    this.selected,
    this.highlight,
    this.colouring = false,
    this.color = 3,
    this.brush = 2,
    this.prompt,
    this.toast,
    this.toastId = 0,
    this.save = SaveState.saved,
    this.canUndo = false,
  });

  MapLayer? get layer => doc?.layer(layerId);

  static const outsideTabs = ['stiker', 'gambar', 'jalur', 'penanda'];
  static const insideTabs = ['perabot', 'mainan', 'ruangan', 'penanda'];

  List<String> get tabs => layerId == 'dalam' ? insideTabs : outsideTabs;

  MapItem? get selectedItem {
    for (final i in layer?.items ?? const <MapItem>[]) {
      if (i.id == selected) return i;
    }
    return null;
  }

  bool get canRotate =>
      selectedItem != null && pack?.components[selectedItem!.c]?.rotatable == true;

  MapEditorState copyWith({
    bool? loading,
    bool? missing,
    MapDoc? doc,
    PpPack? pack,
    PpFamily? family,
    String? layerId,
    String? turn,
    String? tab,
    String? Function()? component,
    String? Function()? selected,
    String? Function()? highlight,
    bool? colouring,
    int? color,
    int? brush,
    String? prompt,
    String? toast,
    SaveState? save,
    bool? canUndo,
  }) => MapEditorState(
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    doc: doc ?? this.doc,
    pack: pack ?? this.pack,
    family: family ?? this.family,
    layerId: layerId ?? this.layerId,
    turn: turn ?? this.turn,
    tab: tab ?? this.tab,
    component: component != null ? component() : this.component,
    selected: selected != null ? selected() : this.selected,
    highlight: highlight != null ? highlight() : this.highlight,
    colouring: colouring ?? this.colouring,
    color: color ?? this.color,
    brush: brush ?? this.brush,
    prompt: prompt ?? this.prompt,
    toast: toast ?? this.toast,
    toastId: toast != null ? toastId + 1 : toastId,
    save: save ?? this.save,
    canUndo: canUndo ?? this.canUndo,
  );
}

class MapEditorCubit extends Cubit<MapEditorState> {
  static const maxUndo = 50;
  static const syncEvery = Duration(seconds: 60);

  final String mapId;
  final MapStore store;
  final MapSync sync;
  final PackCache packs;
  final PpFamilySource families;
  final PpTts tts;
  final Random _random;

  /// Document and highlight before each operation.
  final _undo = <(MapDoc, String?)>[];
  StreamSubscription<String>? _changes;
  Timer? _periodic;
  (MapDoc, String?)? _dragStart;

  MapEditorCubit({
    required this.mapId,
    required this.store,
    required this.sync,
    required this.packs,
    required this.families,
    required this.tts,
    Random? random,
  }) : _random = random ?? Random.secure(),
       super(const MapEditorState());

  String _id() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(8, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  Future<void> load() async {
    final map = await store.get(mapId);
    if (map == null) {
      emit(state.copyWith(loading: false, missing: true));
      return;
    }
    final family = await families.load();
    var pack = await packs.current();
    // A map drawn with a newer library: fetch it on any network.
    final unknown = map.doc.layers.any(
      (l) => l.items.any((i) => !pack.components.containsKey(i.c)),
    );
    if (unknown && await packs.check(needed: true)) {
      pack = await packs.current();
    }
    if (isClosed) return;
    final layerId = map.doc.layer('luar') != null ? 'luar' : 'dalam';
    emit(
      state.copyWith(
        loading: false,
        doc: map.doc,
        pack: pack,
        family: family,
        layerId: layerId,
        tab: layerId == 'dalam' ? 'perabot' : 'stiker',
      ),
    );
    _changes = sync.changes.where((id) => id == mapId).listen((_) => _reload());
    _periodic = Timer.periodic(syncEvery, (_) => syncNow());
    unawaited(syncNow());
  }

  /// A merge or a pull changed the drawing: show it, and forget the undo log,
  /// which would otherwise undo the other phone's work.
  Future<void> _reload() async {
    final map = await store.get(mapId);
    if (isClosed) return;
    if (map == null) {
      emit(state.copyWith(missing: true));
      return;
    }
    _undo.clear();
    final lost = sync.lostChanges;
    sync.lostChanges = false;
    emit(
      state.copyWith(
        doc: map.doc,
        canUndo: false,
        selected: () => null,
        highlight: () => null,
        toast: lost ? PpStrings.lostChanges : null,
      ),
    );
  }

  Future<void> syncNow() async {
    await sync.flush();
    final outcome = await sync.syncMap(mapId);
    if (isClosed) return;
    emit(
      state.copyWith(
        save: outcome == SyncOutcome.offline
            ? SaveState.offline
            : SaveState.saved,
      ),
    );
  }

  /// Applies an operation: remembers the old document, saves the new one.
  void _commit(MapDoc next, {String? Function()? highlight, bool log = true}) {
    if (log) _remember((state.doc!, state.highlight));
    sync.edited(next);
    emit(
      state.copyWith(
        doc: next,
        highlight: highlight,
        canUndo: _undo.isNotEmpty,
        save: SaveState.saving,
      ),
    );
    unawaited(_markSaved(next));
  }

  Future<void> _markSaved(MapDoc doc) async {
    await Future<void>.delayed(MapSync.saveDelay);
    await sync.flush();
    if (!isClosed && identical(state.doc, doc)) {
      emit(state.copyWith(save: SaveState.saved));
    }
  }

  void _remember((MapDoc, String?) entry) {
    _undo.add(entry);
    if (_undo.length > maxUndo) _undo.removeAt(0);
  }

  void undo() {
    if (_undo.isEmpty) return;
    final (doc, highlight) = _undo.removeLast();
    _commit(doc, highlight: () => highlight, log: false);
    emit(
      state.copyWith(
        selected: () => null,
        layerId: doc.layer(state.layerId) == null ? doc.layers.first.id : null,
        canUndo: _undo.isNotEmpty,
      ),
    );
  }

  void setLayer(String id) {
    if (state.doc?.layer(id) == null || id == state.layerId) return;
    emit(
      state.copyWith(
        layerId: id,
        tab: id == 'dalam' ? 'perabot' : 'stiker',
        component: () => null,
        selected: () => null,
        colouring: false,
      ),
    );
  }

  void setTurn(String turn) => emit(state.copyWith(turn: turn));

  void setTab(String tab) =>
      emit(state.copyWith(tab: tab, component: () => null, colouring: false));

  void pick(String id) => emit(
    state.copyWith(
      component: () => state.component == id ? null : id,
      selected: () => null,
      colouring: false,
    ),
  );

  void toggleColouring() => emit(
    state.copyWith(
      colouring: !state.colouring,
      component: () => null,
      selected: () => null,
    ),
  );

  void setBrush({int? color, int? width}) =>
      emit(state.copyWith(color: color, brush: width));

  ComponentMeta? _meta(String? id) =>
      id == null ? null : state.pack?.components[id];

  MapItem? itemAt(int x, int y) {
    final items = state.layer?.items ?? const <MapItem>[];
    for (final item in items.reversed) {
      if (Footprint.of(item, _meta(item.c)).contains(x, y)) return item;
    }
    return null;
  }

  /// The free cell nearest to the tap where the footprint fits: rings of
  /// Chebyshev distance, each scanned row by row.
  Point<int>? freeCell(int x, int y, ComponentMeta meta, {int rot = 0}) {
    final doc = state.doc!, layer = state.layer!;
    bool free(int cx, int cy) {
      final foot = Footprint.at(cx, cy, meta, rot);
      return foot.inGrid(doc.cols, doc.rows) &&
          !layer.items.any(
            (i) => foot.overlaps(Footprint.of(i, _meta(i.c))),
          );
    }

    final reach = max(doc.cols, doc.rows);
    for (var d = 0; d < reach; d++) {
      for (var cy = y - d; cy <= y + d; cy++) {
        for (var cx = x - d; cx <= x + d; cx++) {
          if (max((cx - x).abs(), (cy - y).abs()) == d && free(cx, cy)) {
            return Point(cx, cy);
          }
        }
      }
    }
    return null;
  }

  String? _roomAt(MapLayer layer, int x, int y) {
    for (final r in layer.rooms) {
      if (r.contains(x, y)) return r.id;
    }
    return null;
  }

  /// A tap on the map: place the chosen component, enter the house, or select.
  void tapCell(int x, int y) {
    if (state.doc == null || state.colouring) return;
    final meta = _meta(state.component);
    if (meta != null && !meta.isPath) {
      _place(meta, x, y);
      return;
    }
    final item = itemAt(x, y);
    if (item != null && _meta(item.c)?.linksLayer == true && meta == null) {
      enter();
      return;
    }
    emit(state.copyWith(selected: () => item?.id));
  }

  void enter() => setLayer('dalam');

  void _place(ComponentMeta meta, int x, int y) {
    final layer = state.layer!;
    final total = state.doc!.layers.fold(0, (n, l) => n + l.items.length);
    final at = total >= 300 ? null : freeCell(x, y, meta);
    if (at == null) {
      emit(state.copyWith(toast: 'Petanya sudah penuh.'));
      return;
    }
    final item = MapItem(
      id: _id(),
      c: meta.id,
      x: at.x,
      y: at.y,
      by: state.turn,
      room: _roomAt(layer, at.x, at.y),
    );
    _commit(
      state.doc!.withLayer(layer.copyWith(items: [...layer.items, item])),
      highlight: () => item.id,
    );
    _after(meta);
  }

  /// The turn passes on, and the family hears who placed what (R2.2).
  void _after(ComponentMeta meta) {
    final nick = state.family.nickname, parent = state.family.parentLabel;
    final child = state.turn == 'child';
    final what = meta.label.toLowerCase();
    final prompt = child
        ? 'Hebat, $nick menaruh $what. Sekarang giliran $parent!'
        : '$parent menaruh $what. Sekarang giliran $nick!';
    emit(
      state.copyWith(
        turn: child ? 'parent' : 'child',
        prompt: prompt,
        toast: meta.unsafe
            ? 'Hati-hati: petunjuk tidak boleh diletakkan di dekat $what.'
            : null,
      ),
    );
    unawaited(tts.speak(prompt));
  }

  /// Call before the first [moveItem] of a drag, so it is one undo step.
  void dragStart() => _dragStart = state.doc == null
      ? null
      : (state.doc!, state.highlight);

  void moveItem(String id, int x, int y) {
    final layer = state.layer;
    if (layer == null) return;
    final i = layer.items.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final item = layer.items[i];
    final meta = _meta(item.c);
    if (item.x == x && item.y == y) return;
    final foot = Footprint.at(x, y, meta, item.rot);
    if (!foot.inGrid(state.doc!.cols, state.doc!.rows)) return;
    final room = _roomAt(layer, x, y);
    final items = [...layer.items]
      ..[i] = item.copyWith(x: x, y: y, room: room, noRoom: room == null);
    // One undo step for a whole drag.
    final start = _dragStart;
    if (start != null) {
      _remember(start);
      _dragStart = null;
      _commit(state.doc!.withLayer(layer.copyWith(items: items)), log: false);
    } else {
      _commit(state.doc!.withLayer(layer.copyWith(items: items)), log: false);
    }
  }

  void dragEnd() => _dragStart = null;

  void rotate() {
    final item = state.selectedItem;
    if (item == null || !state.canRotate) return;
    final layer = state.layer!;
    final meta = _meta(item.c)!;
    final rot = (item.rot + 90) % 360;
    final doc = state.doc!;
    var x = item.x, y = item.y;
    final foot = Footprint.at(x, y, meta, rot);
    // Swapped sides may stick out at the edge: pull it back in.
    x = min(x, doc.cols - foot.w);
    y = min(y, doc.rows - foot.h);
    _commit(
      doc.withLayer(
        layer.copyWith(
          items: [
            for (final e in layer.items)
              e.id == item.id ? e.copyWith(rot: rot, x: x, y: y) : e,
          ],
        ),
      ),
    );
  }

  void deleteSelected() {
    final item = state.selectedItem;
    if (item == null) return;
    final layer = state.layer!;
    _commit(
      state.doc!.withLayer(
        layer.copyWith(
          items: [
            for (final e in layer.items)
              if (e.id != item.id) e,
          ],
        ),
      ),
      highlight: () => null,
    );
    emit(state.copyWith(selected: () => null));
  }

  static String? _name(String raw) {
    final name = raw.trim();
    return name.isEmpty || name.runes.length > 24 ? null : name;
  }

  /// The room keeps its kind, so renaming never makes it safe (R1.5).
  void renameRoom(String id, String raw) {
    final name = _name(raw);
    final layer = state.layer;
    if (name == null || layer == null) return;
    _commit(
      state.doc!.withLayer(
        layer.copyWith(
          rooms: [
            for (final r in layer.rooms) r.id == id ? r.rename(name) : r,
          ],
        ),
      ),
    );
  }

  /// A place name, in the middle of the layer; it can be renamed.
  void addLabel(String raw) {
    final name = _name(raw);
    final layer = state.layer;
    if (name == null || layer == null || layer.labels.length >= 20) return;
    final doc = state.doc!;
    final label = MapLabel(
      id: _id(),
      text: name,
      x: doc.cols ~/ 2 - 1,
      y: (doc.rows ~/ 2 + layer.labels.length) % doc.rows,
      by: state.turn,
    );
    _commit(
      doc.withLayer(layer.copyWith(labels: [...layer.labels, label])),
    );
  }

  /// Freehand input in cell units: a path component or colouring.
  void drawn(List<Point<double>> points) {
    if (state.colouring) {
      _stroke(points);
    } else {
      _path(points);
    }
  }

  void _path(List<Point<double>> raw) {
    final meta = _meta(state.component);
    final layer = state.layer;
    if (meta == null || !meta.isPath || layer == null) return;
    if (layer.paths.length >= 40) {
      emit(state.copyWith(toast: 'Jalurnya sudah banyak sekali.'));
      return;
    }
    final doc = state.doc!;
    var cells = pathPoints(raw, doc.cols, doc.rows);
    if (cells.length < 2) return;
    if (meta.connects) {
      cells = snapEnds(cells, [
        for (final p in layer.paths)
          if (p.c == meta.id) ...[p.pts.first, p.pts.last],
      ]);
      if (cells.length < 2) return;
    }
    final path = MapPath(id: _id(), c: meta.id, pts: cells, by: state.turn);
    _commit(
      doc.withLayer(layer.copyWith(paths: [...layer.paths, path])),
    );
    _after(meta);
  }

  void _stroke(List<Point<double>> raw) {
    final layer = state.layer;
    if (layer == null || raw.length < 2) return;
    if (layer.strokes.length >= 40) {
      emit(state.copyWith(toast: 'Warnanya sudah penuh.'));
      return;
    }
    final doc = state.doc!;
    final pts = strokePoints(raw, doc.cols, doc.rows);
    if (pts.length < 2) return;
    final stroke = MapStroke(
      id: _id(),
      color: state.color,
      width: state.brush,
      pts: pts,
      by: state.turn,
    );
    _commit(
      doc.withLayer(layer.copyWith(strokes: [...layer.strokes, stroke])),
    );
  }

  /// R1.6: the missing layer, with a door between the two.
  Future<void> addLayer() async {
    final doc = state.doc;
    if (doc == null || doc.twoLayers) return;
    final addInside = doc.layer('dalam') == null;
    final source = state.pack?.template(
      addInside ? 'dalam_rumah' : 'rumah_halaman',
    );
    final id = addInside ? 'dalam' : 'luar';
    final template = source?.doc == null
        ? null
        : MapDoc.fromJson(source!.doc!).layer(id);
    final added = MapLayer(
      id: id,
      base: template?.base ?? (addInside ? 'denah_2kamar_v1' : 'halaman_v2'),
      rooms: addInside ? template?.rooms ?? const [] : const [],
    );
    const door = MapDoor(
      id: 'door_front',
      a: DoorEnd('dalam', 7, 16),
      b: DoorEnd('luar', 4, 6),
    );
    // Tapping a house on the outside layer opens the inside.
    final outside = addInside ? doc.layer('luar')! : added;
    final houses = outside.items.where((i) => _meta(i.c)?.linksLayer == true);
    final house = houses.isEmpty
        ? MapItem(
            id: _id(),
            c: 'rumah',
            x: 3,
            y: 4,
            by: 'parent',
            links: door.id,
          )
        : null;
    final linked = outside.copyWith(
      items: [
        ...outside.items.map(
          (i) => houses.isNotEmpty && i.id == houses.first.id
              ? MapItem(
                  id: i.id,
                  c: i.c,
                  x: i.x,
                  y: i.y,
                  rot: i.rot,
                  by: i.by,
                  links: door.id,
                )
              : i,
        ),
        if (house != null && _meta('rumah') != null) house,
      ],
    );
    final layers = addInside ? [added, linked] : [doc.layers.first, linked];
    _commit(doc.copyWith(layers: layers, doors: const [door]));
    setLayer(id);
  }

  @override
  Future<void> close() async {
    _periodic?.cancel();
    await _changes?.cancel();
    unawaited(tts.stop());
    // Leaving the editor saves and sends the last edit.
    unawaited(sync.flush().then((_) => sync.syncMap(mapId)));
    return super.close();
  }
}
