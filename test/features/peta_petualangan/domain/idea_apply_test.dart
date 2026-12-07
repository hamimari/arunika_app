import 'package:arunika_app/features/peta_petualangan/domain/component.dart';
import 'package:arunika_app/features/peta_petualangan/domain/idea_apply.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:flutter_test/flutter_test.dart';

const _pack = <String, ComponentMeta>{
  'kasur': ComponentMeta(id: 'kasur', w: 1, h: 2),
  'sofa': ComponentMeta(id: 'sofa', w: 2),
  'bunga': ComponentMeta(id: 'bunga'),
  'kompor': ComponentMeta(id: 'kompor', unsafe: true),
};

MapDoc _doc(List<MapItem> inside, [List<MapItem> outside = const []]) => MapDoc(
  mapId: 'm',
  name: 'Peta',
  template: 'rumah_halaman',
  layers: [
    MapLayer(id: 'dalam', items: inside),
    MapLayer(id: 'luar', items: outside),
  ],
);

void main() {
  var n = 0;
  List<(int, int, String)> cells(MapDoc doc, List<IdeaStep> steps) => [
    for (final c in applyIdea(
      doc: doc,
      pack: _pack,
      steps: steps,
      newId: () => 'c${n++}',
    ))
      (c.x, c.y, c.layer),
  ];

  group('idea_apply_test', () {
    test('ring order: first free cell of ring 1, row by row', () {
      final doc = _doc(const [MapItem(id: 'a', c: 'bunga', x: 5, y: 5)]);
      expect(cells(doc, const [IdeaStep('bunga', 'dalam')]), [(4, 4, 'dalam')]);
      // The second step on the same item takes the next cell.
      expect(
        cells(doc, const [
          IdeaStep('bunga', 'dalam'),
          IdeaStep('bunga', 'dalam'),
        ]),
        [(4, 4, 'dalam'), (5, 4, 'dalam')],
      );
    });

    test('ring 2 is used when ring 1 is unsafe', () {
      final doc = _doc(const [
        MapItem(id: 'a', c: 'bunga', x: 5, y: 5),
        MapItem(id: 'b', c: 'kompor', x: 5, y: 5),
      ]);
      expect(cells(doc, const [IdeaStep('bunga', 'dalam')]), [(3, 3, 'dalam')]);
    });

    test('skip missing, treasure last', () {
      final doc = _doc(
        const [MapItem(id: 'a', c: 'kasur', x: 1, y: 1)],
        const [MapItem(id: 'b', c: 'bunga', x: 8, y: 8)],
      );
      final clues = applyIdea(
        doc: doc,
        pack: _pack,
        steps: const [
          IdeaStep('kasur', 'dalam'),
          IdeaStep('sofa', 'dalam'),
          IdeaStep('bunga', 'luar'),
        ],
        newId: () => 'c${n++}',
      );
      expect(clues.map((c) => c.position), [1, 2]);
      expect(clues.map((c) => c.isTreasure), [false, true]);
      expect(clues.last.layer, 'luar');
    });

    test('an idea with nothing on the map places nothing', () {
      expect(cells(_doc(const []), const [IdeaStep('sofa', 'dalam')]), isEmpty);
    });
  });
}
