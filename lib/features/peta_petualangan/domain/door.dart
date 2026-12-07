/// One side of a door: a cell on a layer.
class DoorEnd {
  final String layer;
  final int x;
  final int y;

  const DoorEnd(this.layer, this.x, this.y);

  factory DoorEnd.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'layer', 'x', 'y'});
    return DoorEnd(j['layer'] as String, j['x'] as int, j['y'] as int);
  }

  Map<String, dynamic> toJson() => {'layer': layer, 'x': x, 'y': y};
}

/// A door joining a cell on `dalam` to a cell on `luar`.
class MapDoor {
  final String id;
  final DoorEnd a;
  final DoorEnd b;

  const MapDoor({required this.id, required this.a, required this.b});

  factory MapDoor.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {'id', 'a', 'b'});
    return MapDoor(
      id: j['id'] as String,
      a: DoorEnd.fromJson((j['a'] as Map).cast<String, dynamic>()),
      b: DoorEnd.fromJson((j['b'] as Map).cast<String, dynamic>()),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'a': a.toJson(), 'b': b.toJson()};

  bool joins(String one, String other) =>
      (a.layer == one && b.layer == other) ||
      (a.layer == other && b.layer == one);

  DoorEnd? endOn(String layer) =>
      a.layer == layer ? a : (b.layer == layer ? b : null);
}

/// Throws when [json] has a key outside [allowed]: map documents are strict.
void requireKeys(Map<String, dynamic> json, Set<String> allowed) {
  for (final k in json.keys) {
    if (!allowed.contains(k)) {
      throw FormatException('unknown field "$k"');
    }
  }
}
