import 'dart:convert';

import 'component.dart';
import 'raster.dart';

class DocProblem {
  final String path;
  final String code;

  const DocProblem(this.path, this.code);

  factory DocProblem.fromJson(Map<String, dynamic> j) =>
      DocProblem(j['path'] as String? ?? '', j['code'] as String);

  @override
  String toString() => '$code at $path';
}

/// Dart port of `petualangan.ParseDoc` + `ValidateDoc` (design D-DOC), working
/// on the raw JSON so unknown keys are seen. Shape problems are reported
/// alone; the library rules run only on a document of the right shape.
class DocValidator {
  static const maxBytes = 65536;
  static const maxDepth = 8;
  static const maxProblems = 50;
  static const roomKinds = {
    'kamar',
    'ruang_keluarga',
    'dapur',
    'kamar_mandi',
    'toilet',
    'garasi',
    'balkon',
    'tangga',
    'kelas',
    'perpustakaan',
    'kantin',
    'lainnya',
  };

  /// Problems of the document; empty means valid. [pack] null skips the
  /// component checks; [template] drops the `map_id` requirement.
  static List<DocProblem> validate(
    Object? doc, {
    PackMeta? pack,
    String? mapId,
    bool template = false,
  }) {
    if (utf8.encode(jsonEncode(doc)).length > maxBytes) {
      return const [DocProblem('', 'DOC_TOO_LARGE')];
    }
    if (_depth(doc) > maxDepth) return const [DocProblem('', 'DOC_TOO_DEEP')];
    final shape = _Shape(mapId, template);
    shape.document(doc);
    if (shape.problems.isNotEmpty) return _sorted(shape.problems);
    return _sorted(_library((doc as Map).cast<String, dynamic>(), pack));
  }

  static List<DocProblem> _sorted(List<DocProblem> problems) {
    problems.sort((a, b) {
      final byPath = a.path.compareTo(b.path);
      return byPath != 0 ? byPath : a.code.compareTo(b.code);
    });
    return problems.length > maxProblems
        ? problems.sublist(0, maxProblems)
        : problems;
  }

  static int _depth(Object? v) {
    final children = v is Map ? v.values : (v is List ? v : null);
    if (children == null) return 0;
    var deepest = 0;
    for (final c in children) {
      final d = _depth(c);
      if (d > deepest) deepest = d;
    }
    return deepest + 1;
  }
}

String _join(String path, String key) => path.isEmpty ? key : '$path.$key';

List<Object?> _list(Object? v) => v is List ? v : const [];

final _shortId = RegExp(r'^[a-z0-9]{1,12}$');
final _componentId = RegExp(r'^[a-z][a-z0-9_]{1,31}$');
final _doorId = RegExp(r'^door_[a-z0-9_]{1,16}$');
final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

bool _validText(String s, int max) =>
    s.isNotEmpty &&
    s.runes.length <= max &&
    s.trim() == s &&
    !s.runes.any((r) => r < 0x20 || r == 0x7f || r == 0xfffd);

bool _isInt(Object? v) => v is int && v >= -2147483648 && v <= 2147483647;

/// Types, formats, required and unknown keys.
class _Shape {
  final String? mapId;
  final bool template;
  final problems = <DocProblem>[];

  _Shape(this.mapId, this.template);

  void add(String path, String code) => problems.add(DocProblem(path, code));

  /// A key whose value is null counts as absent.
  Map<String, dynamic>? object(
    Object? v,
    String path,
    List<String> required, [
    List<String> optional = const [],
  ]) {
    if (v is! Map) {
      add(path, 'DOC_BAD_VALUE');
      return null;
    }
    for (final k in required) {
      if (v[k] == null) add(_join(path, k), 'DOC_MISSING_FIELD');
    }
    for (final k in v.keys) {
      if (!required.contains(k) && !optional.contains(k)) {
        add(_join(path, '$k'), 'DOC_UNKNOWN_FIELD');
      }
    }
    return v.cast<String, dynamic>();
  }

  List<Object?> array(Map<String, dynamic> m, String path, String key) {
    final v = m[key];
    if (v == null) return const [];
    if (v is List) return v;
    add(_join(path, key), 'DOC_BAD_VALUE');
    return const [];
  }

  int? integer(Map<String, dynamic> m, String path, String key) {
    final v = m[key];
    if (v == null) return null;
    if (_isInt(v)) return v as int;
    add(_join(path, key), 'DOC_BAD_VALUE');
    return null;
  }

  void range(
    Map<String, dynamic> m,
    String path,
    String key,
    bool Function(int) ok,
  ) {
    final n = integer(m, path, key);
    if (n != null && !ok(n)) add(_join(path, key), 'DOC_BAD_VALUE');
  }

  String? str(
    Map<String, dynamic> m,
    String path,
    String key,
    bool Function(String) ok,
  ) {
    final v = m[key];
    if (v == null) return null;
    if (v is String && ok(v)) return v;
    add(_join(path, key), 'DOC_BAD_VALUE');
    return null;
  }

  void points(Map<String, dynamic> m, String path) {
    final list = array(m, path, 'pts');
    for (var i = 0; i < list.length; i++) {
      final p = list[i];
      if (p is! List || p.length != 2 || !p.every(_isInt)) {
        add('${_join(path, 'pts')}[$i]', 'DOC_BAD_VALUE');
      }
    }
  }

  static bool _by(String s) => s == 'child' || s == 'parent';

  void document(Object? tree) {
    final m = object(
      tree,
      '',
      [
        'schema',
        'name',
        'template',
        'pack',
        'grid',
        'layers',
        if (!template) 'map_id',
      ],
      ['doors', 'rev', if (template) 'map_id'],
    );
    if (m == null) return;
    range(m, '', 'schema', (n) => n == 1);
    if (!template) {
      str(
        m,
        '',
        'map_id',
        (s) => _uuid.hasMatch(s) && (mapId == null || s == mapId),
      );
    }
    str(m, '', 'name', (s) => _validText(s, 40));
    str(m, '', 'template', _componentId.hasMatch);
    integer(m, '', 'rev');
    if (m['pack'] != null) {
      final p = object(m['pack'], 'pack', ['id', 'version']);
      if (p != null) {
        str(p, 'pack', 'id', (s) => s == 'komponen');
        range(p, 'pack', 'version', (n) => n >= 0);
      }
    }
    if (m['grid'] != null) {
      final g = object(m['grid'], 'grid', ['cols', 'rows', 'cell']);
      if (g != null) {
        range(g, 'grid', 'cols', (n) => n >= 8 && n <= 32);
        range(g, 'grid', 'rows', (n) => n >= 8 && n <= 32);
        range(g, 'grid', 'cell', (n) => n == 25);
      }
    }
    final layers = array(m, '', 'layers');
    for (var i = 0; i < layers.length; i++) {
      layer(layers[i], 'layers[$i]');
    }
    final doors = array(m, '', 'doors');
    for (var i = 0; i < doors.length; i++) {
      door(doors[i], 'doors[$i]');
    }
  }

  void each(
    Map<String, dynamic> m,
    String path,
    String key,
    List<String> required,
    List<String> optional,
    void Function(Map<String, dynamic> entry, String path) check,
  ) {
    final list = array(m, path, key);
    for (var i = 0; i < list.length; i++) {
      final at = '${_join(path, key)}[$i]';
      final o = object(list[i], at, required, optional);
      if (o != null) check(o, at);
    }
  }

  void layer(Object? v, String path) {
    final m = object(
      v,
      path,
      ['id', 'kind'],
      ['base', 'items', 'paths', 'labels', 'rooms', 'strokes'],
    );
    if (m == null) return;
    final id = str(m, path, 'id', (s) => s == 'dalam' || s == 'luar');
    str(
      m,
      path,
      'kind',
      (s) =>
          (id == 'dalam' && s == 'inside') ||
          (id == 'luar' && s == 'outside') ||
          (id == null && (s == 'inside' || s == 'outside')),
    );
    str(m, path, 'base', _componentId.hasMatch);
    each(
      m,
      path,
      'items',
      ['id', 'c', 'x', 'y', 'rot', 'by'],
      ['room', 'links'],
      (o, p) {
        str(o, p, 'id', _shortId.hasMatch);
        str(o, p, 'c', _componentId.hasMatch);
        integer(o, p, 'x');
        integer(o, p, 'y');
        range(o, p, 'rot', (n) => n == 0 || n == 90 || n == 180 || n == 270);
        str(o, p, 'by', _by);
        str(o, p, 'room', _shortId.hasMatch);
        str(o, p, 'links', _doorId.hasMatch);
      },
    );
    each(m, path, 'paths', ['id', 'c', 'pts', 'by'], [], (o, p) {
      str(o, p, 'id', _shortId.hasMatch);
      str(o, p, 'c', _componentId.hasMatch);
      points(o, p);
      str(o, p, 'by', _by);
    });
    each(m, path, 'labels', ['id', 'text', 'x', 'y', 'by'], [], (o, p) {
      str(o, p, 'id', _shortId.hasMatch);
      str(o, p, 'text', (s) => _validText(s, 24));
      integer(o, p, 'x');
      integer(o, p, 'y');
      str(o, p, 'by', _by);
    });
    if (_list(m['rooms']).isNotEmpty && id == 'luar') {
      add(_join(path, 'rooms'), 'DOC_BAD_VALUE');
    }
    each(m, path, 'rooms', ['id', 'name', 'kind', 'rect'], [], (o, p) {
      str(o, p, 'id', _shortId.hasMatch);
      str(o, p, 'name', (s) => _validText(s, 24));
      str(o, p, 'kind', DocValidator.roomKinds.contains);
      final rect = o['rect'];
      if (rect != null &&
          (rect is! List ||
              rect.length != 4 ||
              !rect.every(_isInt) ||
              (rect[2] as int) < 1 ||
              (rect[3] as int) < 1)) {
        add(_join(p, 'rect'), 'DOC_BAD_VALUE');
      }
    });
    each(m, path, 'strokes', ['id', 'color', 'width', 'pts'], ['by'], (o, p) {
      str(o, p, 'id', _shortId.hasMatch);
      range(o, p, 'color', (n) => n >= 0 && n <= 11);
      range(o, p, 'width', (n) => n >= 1 && n <= 3);
      points(o, p);
      str(o, p, 'by', _by);
    });
  }

  void door(Object? v, String path) {
    final m = object(v, path, ['id', 'a', 'b']);
    if (m == null) return;
    str(m, path, 'id', _doorId.hasMatch);
    String? end(String key) {
      if (m[key] == null) return null;
      final at = _join(path, key);
      final o = object(m[key], at, ['layer', 'x', 'y']);
      if (o == null) return null;
      final layer = str(o, at, 'layer', (s) => s == 'dalam' || s == 'luar');
      integer(o, at, 'x');
      integer(o, at, 'y');
      return layer;
    }

    final a = end('a'), b = end('b');
    if (a != null && a == b) add(path, 'DOC_BAD_VALUE');
  }
}

/// Counts, unique ids, known components, layers, bounds and references.
List<DocProblem> _library(Map<String, dynamic> doc, PackMeta? pack) {
  final out = <DocProblem>[];
  void add(String path, String code) => out.add(DocProblem(path, code));
  final cols = (doc['grid'] as Map)['cols'] as int;
  final rows = (doc['grid'] as Map)['rows'] as int;
  bool inGrid(int x, int y) => x >= 0 && y >= 0 && x < cols && y < rows;
  List<Map<String, dynamic>> maps(Object? v) => [
    for (final e in _list(v)) (e as Map).cast<String, dynamic>(),
  ];

  final layers = maps(doc['layers']);
  final doors = maps(doc['doors']);
  if (layers.isEmpty || layers.length > 2) add('layers', 'DOC_LIMIT');
  if (doors.length > 3) add('doors', 'DOC_LIMIT');
  final layerIds = <String>{};
  for (var i = 0; i < layers.length; i++) {
    if (!layerIds.add(layers[i]['id'] as String)) {
      add('layers[$i].id', 'DOC_DUPLICATE_ID');
    }
  }
  final doorIds = <String>{};
  for (var i = 0; i < doors.length; i++) {
    if (!doorIds.add(doors[i]['id'] as String)) {
      add('doors[$i].id', 'DOC_DUPLICATE_ID');
    }
    for (final key in ['a', 'b']) {
      final end = (doors[i][key] as Map).cast<String, dynamic>();
      if (!layerIds.contains(end['layer'])) {
        add('doors[$i].$key.layer', 'DOC_BAD_REF');
      } else if (!inGrid(end['x'] as int, end['y'] as int)) {
        add('doors[$i].$key', 'DOC_OUT_OF_BOUNDS');
      }
    }
  }

  final seen = <String, Set<String>>{};
  void unique(String collection, Map<String, dynamic> e, String path) {
    if (!(seen[collection] ??= {}).add(e['id'] as String)) {
      add('$path.id', 'DOC_DUPLICATE_ID');
    }
  }

  var items = 0;
  for (var li = 0; li < layers.length; li++) {
    final layer = layers[li];
    final lp = 'layers[$li]';
    final layerId = layer['id'] as String;
    items += _list(layer['items']).length;
    for (final (key, max) in [
      ('paths', 40),
      ('labels', 20),
      ('rooms', 12),
      ('strokes', 40),
    ]) {
      if (_list(layer[key]).length > max) add('$lp.$key', 'DOC_LIMIT');
    }
    final rooms = <String>{};
    final roomList = maps(layer['rooms']);
    for (var i = 0; i < roomList.length; i++) {
      final p = '$lp.rooms[$i]';
      unique('rooms', roomList[i], p);
      rooms.add(roomList[i]['id'] as String);
      final r = (roomList[i]['rect'] as List).cast<int>();
      if (r[0] < 0 || r[1] < 0 || r[2] > cols - r[0] || r[3] > rows - r[1]) {
        add('$p.rect', 'DOC_OUT_OF_BOUNDS');
      }
    }
    ComponentMeta? component(String c, String path) {
      if (pack == null) return null;
      final meta = pack[c];
      if (meta == null) {
        add('$path.c', 'DOC_UNKNOWN_COMPONENT');
        return null;
      }
      if (!meta.allowedOn(layerId)) add('$path.c', 'DOC_LAYER_MISMATCH');
      return meta;
    }

    final itemList = maps(layer['items']);
    for (var i = 0; i < itemList.length; i++) {
      final it = itemList[i];
      final p = '$lp.items[$i]';
      unique('items', it, p);
      final room = it['room'] as String?;
      final links = it['links'] as String?;
      if (room != null && !rooms.contains(room)) {
        add('$p.room', 'DOC_BAD_REF');
      }
      if (links != null && !doorIds.contains(links)) {
        add('$p.links', 'DOC_BAD_REF');
      }
      final meta = component(it['c'] as String, p);
      if (meta == null) continue;
      final rot = it['rot'] as int;
      if (rot != 0 && !meta.rotatable) add('$p.rot', 'DOC_BAD_VALUE');
      if (links != null && !meta.linksLayer) {
        add('$p.links', 'DOC_BAD_VALUE');
      }
      final foot = Footprint.at(it['x'] as int, it['y'] as int, meta, rot);
      if (!foot.inGrid(cols, rows)) add(p, 'DOC_OUT_OF_BOUNDS');
    }
    final paths = maps(layer['paths']);
    for (var i = 0; i < paths.length; i++) {
      final p = '$lp.paths[$i]';
      unique('paths', paths[i], p);
      final pts = _list(paths[i]['pts']).cast<List>();
      if (pts.length < 2 || pts.length > 30) add('$p.pts', 'DOC_LIMIT');
      for (var j = 0; j < pts.length; j++) {
        if (!inGrid(pts[j][0] as int, pts[j][1] as int)) {
          add('$p.pts[$j]', 'DOC_OUT_OF_BOUNDS');
        }
      }
      final meta = component(paths[i]['c'] as String, p);
      if (meta != null && !meta.isPath) add('$p.c', 'DOC_BAD_VALUE');
    }
    final labels = maps(layer['labels']);
    for (var i = 0; i < labels.length; i++) {
      final p = '$lp.labels[$i]';
      unique('labels', labels[i], p);
      if (!inGrid(labels[i]['x'] as int, labels[i]['y'] as int)) {
        add(p, 'DOC_OUT_OF_BOUNDS');
      }
    }
    final strokes = maps(layer['strokes']);
    for (var i = 0; i < strokes.length; i++) {
      final p = '$lp.strokes[$i]';
      unique('strokes', strokes[i], p);
      final pts = _list(strokes[i]['pts']).cast<List>();
      if (pts.length < 2 || pts.length > 60) add('$p.pts', 'DOC_LIMIT');
      for (var j = 0; j < pts.length; j++) {
        final x = pts[j][0] as int, y = pts[j][1] as int;
        if (x < 0 || y < 0 || x > cols * 4 || y > rows * 4) {
          add('$p.pts[$j]', 'DOC_OUT_OF_BOUNDS');
        }
      }
    }
  }
  if (items > 300) add('layers', 'DOC_LIMIT');
  return out;
}
