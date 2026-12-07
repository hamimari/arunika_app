import 'package:arunika_app/features/peta_petualangan/domain/hunt_validator.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  final cases = fixtures('validator');
  final filter = bundledFilter();

  test('holds the 60 shared cases', () {
    expect(cases, hasLength(60));
    expect(cases.map((c) => c['name']).toSet(), hasLength(60));
  });

  group('hunt_validator_fixtures_test', () {
    for (final c in cases) {
      test(c['name'] as String, () {
        final hunt = (c['hunt'] as Map).cast<String, dynamic>();
        final result = HuntValidator.validate(
          doc: MapDoc.fromJson((c['doc'] as Map).cast<String, dynamic>()),
          clues: [
            for (final clue in hunt['clues'] as List)
              Clue.fromJson((clue as Map).cast<String, dynamic>()),
          ],
          checklist: Checklist.fromJson(
            (hunt['checklist'] as Map).cast<String, dynamic>(),
          ),
          pack: packOf(c['pack']),
          maxClues: (c['limits'] as Map)['max_clues'] as int,
          mode: ValidationMode.values.byName(c['mode'] as String),
          filter: filter,
        );
        final expected = (c['expected'] as Map).cast<String, dynamic>();

        List<Object?> problem(Map<dynamic, dynamic> p) => [
          p['code'],
          p['position'],
          p['detail'],
        ];
        expect(
          [for (final p in result.problems) problem(p.toJson())],
          [for (final p in expected['problems'] as List) problem(p as Map)],
        );
        expect(
          [
            for (final w in result.warnings)
              [w.code, w.position, w.reasons],
          ],
          [
            for (final w in expected['warnings'] as List)
              [
                (w as Map)['code'],
                w['position'],
                (w['reasons'] as List?) ?? const [],
              ],
          ],
        );
        expect(
          [
            for (final n in result.clues)
              [n.position, n.anchorItem, n.roomId, n.crossesDoor],
          ],
          [
            for (final n in expected['normalized'] as List)
              [
                (n as Map)['position'],
                n['anchor_item'],
                n['room_id'],
                n['crosses_door'],
              ],
          ],
        );
      });
    }
  });
}
