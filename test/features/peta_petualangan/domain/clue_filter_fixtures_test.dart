import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  final cases = fixtures('clue_filter');
  final filter = bundledFilter();

  test('holds at least 80 shared cases', () {
    expect(cases.length, greaterThanOrEqualTo(80));
  });

  group('clue_filter_fixtures_test', () {
    for (final c in cases) {
      test(c['name'] as String, () {
        expect(filter.check(c['text'] as String), c['expected']);
      });
    }
  });
}
