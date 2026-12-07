import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_merge.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

MapDoc _doc(Object? raw) =>
    MapDoc.fromJson((raw as Map).cast<String, dynamic>());

/// The document with every keyed collection ordered by id.
Object? _byId(MapDoc doc) {
  Object? walk(Object? v) {
    if (v is Map) {
      return {for (final e in v.entries) e.key: walk(e.value)};
    }
    if (v is! List) return v;
    final out = [for (final e in v) walk(e)];
    if (out.every((e) => e is Map && e['id'] != null)) {
      out.sort(
        (a, b) => '${(a as Map)['id']}'.compareTo('${(b as Map)['id']}'),
      );
    }
    return out;
  }

  return walk(doc.toJson()..remove('rev'));
}

void main() {
  final cases = fixtures('merge');

  group('map_merge_test', () {
    for (final c in cases) {
      test(c['name'] as String, () {
        final merged = mergeDocs(
          _doc(c['base']),
          _doc(c['local']),
          _doc(c['server']),
        );
        expect(merged.doc.toJson(), _doc(c['expected']).toJson());
      });
    }

    // Order follows the server's, then local additions (D-MERGE), so the
    // properties compare each collection by id.
    test('merge(B, L, B) = L', () {
      for (final c in cases) {
        final b = _doc(c['base']), l = _doc(c['local']);
        expect(
          _byId(mergeDocs(b, l, b).doc),
          _byId(l),
          reason: c['name'] as String,
        );
      }
    });

    test('merge(B, B, S) = S', () {
      for (final c in cases) {
        final b = _doc(c['base']), s = _doc(c['server']);
        expect(
          sameContent(mergeDocs(b, b, s).doc, s),
          isTrue,
          reason: c['name'] as String,
        );
      }
    });
  });

  test('an item whose room was deleted elsewhere loses the reference', () {
    const room = MapRoom(
      id: 'r1',
      name: 'Kamar',
      kind: 'kamar',
      x: 0,
      y: 0,
      w: 3,
      h: 3,
    );
    const bed = MapItem(id: 'a', c: 'kasur', x: 1, y: 1, room: 'r1');
    final base = MapDoc(
      mapId: '11111111-1111-4111-8111-111111111111',
      name: 'Peta',
      template: 'dalam_rumah',
      layers: const [
        MapLayer(id: 'dalam', rooms: [room]),
      ],
    );
    final local = base.withLayer(
      const MapLayer(id: 'dalam', rooms: [room], items: [bed]),
    );
    final server = base.withLayer(const MapLayer(id: 'dalam'));
    final merged = mergeDocs(base, local, server).doc.layers.single;
    expect(merged.rooms, isEmpty);
    expect(merged.items.single.room, isNull);
  });

  test('keeps the server copy when the local edit cannot fit', () {
    final base = MapDoc(
      mapId: '11111111-1111-4111-8111-111111111111',
      name: 'Peta',
      template: 'halaman',
      layers: const [MapLayer(id: 'luar')],
    );
    MapDoc labels(String prefix, int n) => base.withLayer(
      MapLayer(
        id: 'luar',
        labels: [
          for (var i = 0; i < n; i++)
            MapLabel(id: '$prefix$i', text: 'x', x: 1, y: 1),
        ],
      ),
    );
    final result = mergeDocs(base, labels('l', 15), labels('s', 15));
    expect(result.doc.layers.single.labels, hasLength(20));
    expect(result.lostLocal, isTrue);
  });
}
