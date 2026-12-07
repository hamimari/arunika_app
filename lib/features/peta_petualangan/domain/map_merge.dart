import 'dart:convert';

import 'doc_validator.dart';
import 'map_doc.dart';

class MergeResult {
  final MapDoc doc;

  /// True when the local edit could not be kept within the document limits.
  final bool lostLocal;

  const MergeResult(this.doc, {this.lostLocal = false});
}

typedef _Json = Map<String, dynamic>;

const _collections = ['items', 'paths', 'labels', 'rooms', 'strokes'];

bool _same(Object? a, Object? b) =>
    jsonEncode(_sorted(a)) == jsonEncode(_sorted(b));

Object? _sorted(Object? v) {
  if (v is Map) {
    return {
      for (final k in v.keys.map((k) => '$k').toList()..sort())
        k: _sorted(v[k]),
    };
  }
  if (v is List) return [for (final e in v) _sorted(e)];
  return v;
}

/// Design D-MERGE: [base] is the last document the server acknowledged,
/// [local] this phone's, [server] the newer one from the 409.
MergeResult mergeDocs(MapDoc base, MapDoc local, MapDoc server) {
  final b = base.toJson(), l = local.toJson(), s = server.toJson();
  final localOnly = <(List<dynamic>, Object)>[];

  Object? scalar(Object? bv, Object? lv, Object? sv) => _same(lv, bv) ? sv : lv;

  List<dynamic> keyed(List? bs, List? ls, List? ss) {
    Map<String, _Json> index(List? list) => {
      for (final e in list ?? const [])
        (e as Map)['id'] as String: e.cast<String, dynamic>(),
    };
    final bi = index(bs), li = index(ls), si = index(ss);
    final out = <dynamic>[];
    for (final e in si.entries) {
      final inBase = bi[e.key];
      final mine = li[e.key];
      if (inBase != null) {
        // Deletes win over moves and edits.
        if (mine != null) out.add(_same(mine, inBase) ? e.value : mine);
      } else {
        out.add(mine ?? e.value);
      }
    }
    final added = <Object>[];
    for (final e in li.entries) {
      if (si.containsKey(e.key) || bi.containsKey(e.key)) continue;
      out.add(e.value);
      added.add(e.value);
    }
    for (final a in added) {
      localOnly.add((out, a));
    }
    return out;
  }

  Map<String, _Json> layersOf(_Json doc) => {
    for (final layer in doc['layers'] as List)
      (layer as Map)['id'] as String: layer.cast<String, dynamic>(),
  };

  final bl = layersOf(b), ll = layersOf(l), sl = layersOf(s);
  final layers = <_Json>[];
  for (final id in [...sl.keys, ...ll.keys.where((k) => !sl.containsKey(k))]) {
    final sv = sl[id], lv = ll[id], bv = bl[id];
    if (sv == null || lv == null) {
      layers.add({...(sv ?? lv)!});
      continue;
    }
    final layer = <String, dynamic>{
      'id': id,
      'kind': sv['kind'],
      'base': bv == null
          ? sv['base']
          : scalar(bv['base'], lv['base'], sv['base']),
    };
    for (final c in _collections) {
      layer[c] = keyed(bv?[c] as List?, lv[c] as List?, sv[c] as List?);
    }
    layers.add(layer);
  }

  final version = [
    (l['pack'] as Map)['version'] as int,
    (s['pack'] as Map)['version'] as int,
  ].reduce((x, y) => x > y ? x : y);
  final merged = <String, dynamic>{
    'schema': s['schema'],
    'map_id': s['map_id'],
    'name': scalar(b['name'], l['name'], s['name']),
    'template': scalar(b['template'], l['template'], s['template']),
    'pack': {'id': (s['pack'] as Map)['id'], 'version': version},
    'grid': scalar(b['grid'], l['grid'], s['grid']),
    'layers': layers,
    'doors': keyed(
      b['doors'] as List?,
      l['doors'] as List?,
      s['doors'] as List?,
    ),
    if (s['rev'] != null) 'rev': s['rev'],
  };

  // A reference to a room or door the other phone deleted would make the
  // server refuse the whole save, so the item just loses it.
  final doorIds = {for (final d in merged['doors'] as List) (d as Map)['id']};
  for (final layer in layers) {
    final roomIds = {
      for (final r in layer['rooms'] as List? ?? const []) (r as Map)['id'],
    };
    final items = layer['items'] as List?;
    if (items == null) continue;
    for (var i = 0; i < items.length; i++) {
      final item = Map<String, dynamic>.of((items[i] as Map).cast());
      if (item['room'] != null && !roomIds.contains(item['room'])) {
        item.remove('room');
      }
      if (item['links'] != null && !doorIds.contains(item['links'])) {
        item.remove('links');
      }
      if (item.length == (items[i] as Map).length) continue;
      final at = localOnly.indexWhere((e) => identical(e.$2, items[i]));
      if (at >= 0) localOnly[at] = (items, item);
      items[i] = item;
    }
  }

  bool valid() => !DocValidator.validate(
    merged,
  ).any((p) => p.code == 'DOC_LIMIT' || p.code == 'DOC_TOO_LARGE');

  // Over a limit: drop this phone's additions, newest first.
  var dropped = false;
  while (!valid() && localOnly.isNotEmpty) {
    final (list, entry) = localOnly.removeLast();
    list.remove(entry);
    dropped = true;
  }
  if (!valid()) return MergeResult(server, lostLocal: true);
  return MergeResult(MapDoc.fromJson(merged), lostLocal: dropped);
}

/// Deep equality of two documents, ignoring the server's revision number.
bool sameContent(MapDoc a, MapDoc b) =>
    _same(a.toJson()..remove('rev'), b.toJson()..remove('rev'));
