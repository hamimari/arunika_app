import 'dart:convert';

import 'door.dart';
import 'layer.dart';

export 'door.dart';
export 'layer.dart';

/// A schema-1 map document (design D-DOC). Parsing is strict: an unknown key
/// throws, so nothing the server would refuse is ever kept. [toJson] has a
/// stable key order.
class MapDoc {
  final int schema;
  final String mapId;
  final String name;
  final String template;
  final String packId;
  final int packVersion;
  final int cols;
  final int rows;
  final int cell;
  final List<MapLayer> layers;
  final List<MapDoor> doors;
  final int? rev;

  const MapDoc({
    this.schema = 1,
    required this.mapId,
    required this.name,
    required this.template,
    this.packId = 'komponen',
    this.packVersion = 0,
    this.cols = 14,
    this.rows = 18,
    this.cell = 25,
    required this.layers,
    this.doors = const [],
    this.rev,
  });

  factory MapDoc.fromJson(Map<String, dynamic> j) {
    requireKeys(j, const {
      'schema',
      'map_id',
      'name',
      'template',
      'pack',
      'grid',
      'layers',
      'doors',
      'rev',
    });
    final pack = (j['pack'] as Map).cast<String, dynamic>();
    requireKeys(pack, const {'id', 'version'});
    final grid = (j['grid'] as Map).cast<String, dynamic>();
    requireKeys(grid, const {'cols', 'rows', 'cell'});
    return MapDoc(
      schema: j['schema'] as int,
      mapId: j['map_id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      template: j['template'] as String? ?? '',
      packId: pack['id'] as String,
      packVersion: pack['version'] as int,
      cols: grid['cols'] as int,
      rows: grid['rows'] as int,
      cell: grid['cell'] as int,
      layers: [
        for (final l in j['layers'] as List)
          MapLayer.fromJson((l as Map).cast<String, dynamic>()),
      ],
      doors: [
        for (final d in (j['doors'] as List?) ?? const [])
          MapDoor.fromJson((d as Map).cast<String, dynamic>()),
      ],
      rev: j['rev'] as int?,
    );
  }

  factory MapDoc.decode(String raw) =>
      MapDoc.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());

  Map<String, dynamic> toJson() => {
    'schema': schema,
    'map_id': mapId,
    'name': name,
    'template': template,
    'pack': {'id': packId, 'version': packVersion},
    'grid': {'cols': cols, 'rows': rows, 'cell': cell},
    'layers': [for (final l in layers) l.toJson()],
    'doors': [for (final d in doors) d.toJson()],
    if (rev != null) 'rev': rev,
  };

  String encode() => jsonEncode(toJson());

  MapLayer? layer(String id) {
    for (final l in layers) {
      if (l.id == id) return l;
    }
    return null;
  }

  bool get twoLayers => layers.length > 1;

  MapDoc copyWith({
    String? mapId,
    String? name,
    int? packVersion,
    List<MapLayer>? layers,
    List<MapDoor>? doors,
    int? rev,
  }) => MapDoc(
    schema: schema,
    mapId: mapId ?? this.mapId,
    name: name ?? this.name,
    template: template,
    packId: packId,
    packVersion: packVersion ?? this.packVersion,
    cols: cols,
    rows: rows,
    cell: cell,
    layers: layers ?? this.layers,
    doors: doors ?? this.doors,
    rev: rev ?? this.rev,
  );

  /// This document with [layer] replaced (same id).
  MapDoc withLayer(MapLayer layer) => copyWith(
    layers: [for (final l in layers) l.id == layer.id ? layer : l],
  );
}
