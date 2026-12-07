import 'dart:math';

import 'door.dart';

List<Point<int>> _points(Object? raw) => [
  for (final p in raw as List)
    Point<int>((p as List)[0] as int, p[1] as int),
];

List<List<int>> _pointsJson(List<Point<int>> pts) => [
  for (final p in pts) [p.x, p.y],
];

List<Map<String, dynamic>> _maps(Object? raw) => [
  for (final e in (raw as List?) ?? const []) (e as Map).cast<String, dynamic>(),
];

class MapItem {
  final String id;
  final String c;
  final int x;
  final int y;
  final int rot;
  final String by;
  final String? room;
  final String? links;

  const MapItem({
    required this.id,
    required this.c,
    required this.x,
    required this.y,
    this.rot = 0,
    this.by = 'parent',
    this.room,
    this.links,
  });

  factory MapItem.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'c', 'x', 'y', 'rot', 'by', 'room', 'links'});
    return MapItem(
      id: j['id'] as String,
      c: j['c'] as String,
      x: j['x'] as int,
      y: j['y'] as int,
      rot: j['rot'] as int? ?? 0,
      by: j['by'] as String? ?? 'parent',
      room: j['room'] as String?,
      links: j['links'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'c': c,
    'x': x,
    'y': y,
    'rot': rot,
    'by': by,
    if (room != null) 'room': room,
    if (links != null) 'links': links,
  };

  MapItem copyWith({int? x, int? y, int? rot, String? room, bool noRoom = false}) =>
      MapItem(
        id: id,
        c: c,
        x: x ?? this.x,
        y: y ?? this.y,
        rot: rot ?? this.rot,
        by: by,
        room: noRoom ? null : (room ?? this.room),
        links: links,
      );
}

class MapPath {
  final String id;
  final String c;
  final List<Point<int>> pts;
  final String by;

  const MapPath({
    required this.id,
    required this.c,
    required this.pts,
    this.by = 'parent',
  });

  factory MapPath.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'c', 'pts', 'by'});
    return MapPath(
      id: j['id'] as String,
      c: j['c'] as String,
      pts: _points(j['pts']),
      by: j['by'] as String? ?? 'parent',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'c': c,
    'pts': _pointsJson(pts),
    'by': by,
  };
}

class MapLabel {
  final String id;
  final String text;
  final int x;
  final int y;
  final String by;

  const MapLabel({
    required this.id,
    required this.text,
    required this.x,
    required this.y,
    this.by = 'parent',
  });

  factory MapLabel.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'text', 'x', 'y', 'by'});
    return MapLabel(
      id: j['id'] as String,
      text: j['text'] as String,
      x: j['x'] as int,
      y: j['y'] as int,
      by: j['by'] as String? ?? 'parent',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'x': x,
    'y': y,
    'by': by,
  };

  MapLabel copyWith({String? text, int? x, int? y}) => MapLabel(
    id: id,
    text: text ?? this.text,
    x: x ?? this.x,
    y: y ?? this.y,
    by: by,
  );
}

class MapRoom {
  final String id;
  final String name;
  final String kind;
  final int x;
  final int y;
  final int w;
  final int h;

  const MapRoom({
    required this.id,
    required this.name,
    required this.kind,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  factory MapRoom.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'name', 'kind', 'rect'});
    final r = (j['rect'] as List).cast<int>();
    return MapRoom(
      id: j['id'] as String,
      name: j['name'] as String,
      kind: j['kind'] as String,
      x: r[0],
      y: r[1],
      w: r[2],
      h: r[3],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind,
    'rect': [x, y, w, h],
  };

  bool contains(int cx, int cy) =>
      cx >= x && cx < x + w && cy >= y && cy < y + h;

  MapRoom rename(String name) =>
      MapRoom(id: id, name: name, kind: kind, x: x, y: y, w: w, h: h);
}

/// Free colouring; points are in quarter cells.
class MapStroke {
  final String id;
  final int color;
  final int width;
  final List<Point<int>> pts;

  /// Who coloured it; absent in shared snapshots.
  final String? by;

  const MapStroke({
    required this.id,
    required this.color,
    required this.width,
    required this.pts,
    this.by,
  });

  factory MapStroke.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'color', 'width', 'pts', 'by'});
    return MapStroke(
      id: j['id'] as String,
      color: j['color'] as int,
      width: j['width'] as int,
      pts: _points(j['pts']),
      by: j['by'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'color': color,
    'width': width,
    'pts': _pointsJson(pts),
    if (by != null) 'by': by,
  };
}

class MapLayer {
  /// `dalam` or `luar`.
  final String id;
  final String? base;
  final List<MapItem> items;
  final List<MapPath> paths;
  final List<MapLabel> labels;
  final List<MapRoom> rooms;
  final List<MapStroke> strokes;

  const MapLayer({
    required this.id,
    this.base,
    this.items = const [],
    this.paths = const [],
    this.labels = const [],
    this.rooms = const [],
    this.strokes = const [],
  });

  String get kind => id == 'dalam' ? 'inside' : 'outside';

  factory MapLayer.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {
      'id',
      'kind',
      'base',
      'items',
      'paths',
      'labels',
      'rooms',
      'strokes',
    });
    return MapLayer(
      id: j['id'] as String,
      base: j['base'] as String?,
      items: [for (final e in _maps(j['items'])) MapItem.fromJson(e)],
      paths: [for (final e in _maps(j['paths'])) MapPath.fromJson(e)],
      labels: [for (final e in _maps(j['labels'])) MapLabel.fromJson(e)],
      rooms: [for (final e in _maps(j['rooms'])) MapRoom.fromJson(e)],
      strokes: [for (final e in _maps(j['strokes'])) MapStroke.fromJson(e)],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'base': base,
    'items': [for (final e in items) e.toJson()],
    'paths': [for (final e in paths) e.toJson()],
    'labels': [for (final e in labels) e.toJson()],
    'rooms': [for (final e in rooms) e.toJson()],
    'strokes': [for (final e in strokes) e.toJson()],
  };

  MapLayer copyWith({
    List<MapItem>? items,
    List<MapPath>? paths,
    List<MapLabel>? labels,
    List<MapRoom>? rooms,
    List<MapStroke>? strokes,
  }) => MapLayer(
    id: id,
    base: base,
    items: items ?? this.items,
    paths: paths ?? this.paths,
    labels: labels ?? this.labels,
    rooms: rooms ?? this.rooms,
    strokes: strokes ?? this.strokes,
  );
}
