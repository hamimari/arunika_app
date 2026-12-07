import 'package:arunika_app/features/peta_petualangan/domain/doc_validator.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

const _mapId = '11111111-1111-4111-8111-111111111111';

void main() {
  final cases = fixtures('doc');

  group('doc_validator_fixtures_test', () {
    for (final c in cases) {
      test(c['name'] as String, () {
        final problems = DocValidator.validate(
          c['doc'],
          pack: packOf(c['pack']),
          mapId: c['map_id'] as String? ?? _mapId,
        );
        expect(
          [
            for (final p in problems) [p.path, p.code],
          ],
          [
            for (final p in c['expected'] as List)
              [(p as Map)['path'], p['code']],
          ],
        );
        // A valid document survives the app's own model unchanged in meaning.
        if (problems.isEmpty) {
          final parsed = MapDoc.fromJson(
            (c['doc'] as Map).cast<String, dynamic>(),
          );
          expect(
            DocValidator.validate(parsed.toJson(), pack: packOf(c['pack'])),
            isEmpty,
          );
        }
      });
    }
  });

  test('rejects a document over 64 KiB and one nested too deep', () {
    expect(
      DocValidator.validate({'name': 'x' * 70000}).single.code,
      'DOC_TOO_LARGE',
    );
    Object? deep = 1;
    for (var i = 0; i < 9; i++) {
      deep = [deep];
    }
    expect(DocValidator.validate(deep).single.code, 'DOC_TOO_DEEP');
  });

  test('the strict model refuses an unknown key', () {
    expect(
      () => MapItem.fromJson({
        'id': 'a',
        'c': 'kasur',
        'x': 0,
        'y': 0,
        'photo': 'x',
      }),
      throwsFormatException,
    );
  });
}
