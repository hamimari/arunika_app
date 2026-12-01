import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/core/angka/prng.dart';
import 'package:arunika_app/core/angka/question_generator.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _flat(List<AngkaPoint> pts) => [
  for (final p in pts) ...[p.x, p.y],
];

/// A question in the golden file's compact form: [count, object_id, size,
/// layout, [x1, y1, …], distractor_id, [dx1, dy1, …], cell_count, review].
List<Object> compact(AngkaQuestion q) => [
  q.count,
  q.objectId,
  q.size,
  q.layout,
  _flat(q.points),
  q.distractorId,
  _flat(q.distractorPoints),
  q.cells.length,
  q.review ? 1 : 0,
];

List<String> _strings(Object? v) => [
  for (final o in (v as List?) ?? const []) o as String,
];

List<AngkaQuestion> generateFrom(Map<String, dynamic> p) =>
    AngkaGenerator.generate(
      min: p['min'] as int,
      max: p['max'] as int,
      count: p['count'] as int,
      objectIds: _strings(p['object_ids']),
      layout: p['layout'] as String,
      seed: p['seed'] as int,
      distractorIds: _strings(p['distractor_ids']),
      distractorMin: (p['distractor_min'] as int?) ?? 0,
      distractorMax: (p['distractor_max'] as int?) ?? 0,
      reviewCount: (p['review_count'] as int?) ?? 0,
      reviewMin: (p['review_min'] as int?) ?? 0,
      reviewMax: (p['review_max'] as int?) ?? 0,
      easyFirst: (p['easy_first'] as bool?) ?? false,
      weak: [for (final w in (p['weak'] as List?) ?? const []) w as int],
    );

/// The same random draw as the Go `randomParams`.
Map<String, dynamic> randomParams(Mulberry32 r, List<String> objects) {
  const maxFor = {
    AngkaGenerator.layoutDice: 6,
    AngkaGenerator.layoutRow: 10,
    AngkaGenerator.layoutCircle: 10,
    AngkaGenerator.layoutScatter: 15,
    AngkaGenerator.layoutTwoRows: 20,
    AngkaGenerator.layoutTenFrame: 20,
    AngkaGenerator.layoutMixed: 15,
  };
  final layout =
      AngkaGenerator.layouts[r.intn(AngkaGenerator.layouts.length)];
  final hi = 1 + r.intn(maxFor[layout]!);
  final lo = 1 + r.intn(hi);
  final count = 5 + r.intn(16);
  final p = <String, dynamic>{
    'min': lo,
    'max': hi,
    'count': count,
    'layout': layout,
    'object_ids': objects.sublist(0, 1 + r.intn(objects.length)),
    'easy_first': r.intn(2) == 0,
  };
  if (layout == AngkaGenerator.layoutMixed) {
    p['distractor_ids'] = ['pisang', 'bola'].sublist(0, 1 + r.intn(2));
    var dmin = 1 + r.intn(3);
    var dmax = dmin + r.intn(3);
    if (hi + dmax > 20) {
      dmax = 20 - hi;
      if (dmin > dmax) dmin = dmax;
    }
    p['distractor_min'] = dmin;
    p['distractor_max'] = dmax;
  }
  if (lo > 1 && r.intn(2) == 0 && AngkaGenerator.maxReview(count) > 0) {
    p['review_count'] = 1 + r.intn(AngkaGenerator.maxReview(count));
    p['review_min'] = 1;
    p['review_max'] = lo - 1;
  }
  if (r.intn(2) == 0) {
    final n = 1 + r.intn(3);
    p['weak'] = [for (var k = 0; k < n; k++) lo + r.intn(hi - lo + 1)];
  }
  p['seed'] = r.next();
  return p;
}

void _expectApart(List<AngkaPoint> pts, int min, String why) {
  for (var a = 0; a < pts.length; a++) {
    for (final b in pts.skip(a + 1)) {
      final dx = pts[a].x - b.x, dy = pts[a].y - b.y;
      expect(dx * dx + dy * dy, greaterThanOrEqualTo(min * min), reason: why);
    }
  }
}

void main() {
  test('mulberry32 matches the canonical JavaScript values', () {
    final r = Mulberry32(1);
    expect([r.next(), r.next(), r.next()], [2693262067, 11749833, 2265367787]);
  });

  test('imul32 keeps the low 32 bits of large products', () {
    expect(imul32(0xFFFFFFFF, 0xFFFFFFFF), 1);
    expect(imul32(0x6D2B79F5, 3), (0x6D2B79F5 * 3) & 0xFFFFFFFF);
  });

  test('reproduces every case of the backend golden fixture', () {
    final cases =
        jsonDecode(
              File(
                'test/fixtures/angka_generator_golden.json',
              ).readAsStringSync(),
            )
            as List;
    expect(cases.length, greaterThanOrEqualTo(600));
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i] as Map<String, dynamic>;
      final got = generateFrom(c['params'] as Map<String, dynamic>);
      expect(
        jsonEncode(got.map(compact).toList()),
        jsonEncode(c['questions']),
        reason: 'case $i',
      );
    }
  });

  test('properties hold over 5,000 random cases', () {
    final r = Mulberry32(99);
    const objects = ['a', 'b', 'c'];
    for (var i = 0; i < 5000; i++) {
      final p = randomParams(r, objects);
      final qs = generateFrom(p);
      final why = 'case $i $p';
      final count = p['count'] as int;
      final lo = p['min'] as int, hi = p['max'] as int;
      final review = (p['review_count'] as int?) ?? 0;
      expect(qs, hasLength(count), reason: why);
      expect(generateFrom(p), qs, reason: 'deterministic: $why');
      final seen = <int>{};
      var reviews = 0;
      for (var k = 0; k < qs.length; k++) {
        final q = qs[k];
        if (q.review) {
          reviews++;
        } else {
          expect(q.count, inInclusiveRange(lo, hi), reason: why);
          seen.add(q.count);
        }
        expect(q.points, hasLength(q.count), reason: why);
        final all = [...q.points, ...q.distractorPoints];
        for (final pt in all) {
          expect(pt.x - q.size ~/ 2, greaterThanOrEqualTo(0), reason: why);
          expect(
            pt.x + q.size ~/ 2,
            lessThanOrEqualTo(AngkaGenerator.areaWidth),
            reason: why,
          );
          expect(pt.y - q.size ~/ 2, greaterThanOrEqualTo(0), reason: why);
          expect(
            pt.y + q.size ~/ 2,
            lessThanOrEqualTo(AngkaGenerator.areaHeight),
            reason: why,
          );
        }
        final scattered =
            q.layout == AngkaGenerator.layoutScatter ||
            q.layout == AngkaGenerator.layoutMixed;
        _expectApart(all, scattered ? q.size + AngkaGenerator.gap : q.size, why);
      }
      expect(reviews, review, reason: why);
      final span = hi - lo + 1;
      if (span <= count - review) {
        expect(seen, hasLength(span), reason: 'every value covered: $why');
      }
    }
  });

  test('easy first puts the smallest counts first', () {
    final qs = AngkaGenerator.generate(
      min: 1,
      max: 5,
      count: 10,
      objectIds: const ['apel'],
      layout: AngkaGenerator.layoutRow,
      seed: 3,
      easyFirst: true,
    );
    expect([qs[0].count, qs[1].count, qs[2].count], [1, 2, 1]);
  });

  test('pick-from-3 options', () {
    expect(AngkaGenerator.pickOptions(1), [1, 2, 3]);
    expect(AngkaGenerator.pickOptions(4), [3, 4, 5]);
  });

  test('ten frame returns its cells and fills them in order', () {
    final q = AngkaGenerator.generate(
      min: 14,
      max: 14,
      count: 5,
      objectIds: const ['bintang'],
      layout: AngkaGenerator.layoutTenFrame,
      seed: 1,
    ).first;
    expect(q.cells, hasLength(20));
    expect(q.points, q.cells.sublist(0, 14));
  });

  test('v1 "rows" reads as row', () {
    final q = AngkaGenerator.generate(
      min: 7,
      max: 7,
      count: 1,
      objectIds: const ['apel'],
      layout: AngkaGenerator.layoutRowsV1,
      seed: 1,
    ).single;
    expect(q.layout, AngkaGenerator.layoutRow);
    expect(q.points[0].y, q.points[3].y);
    expect(q.points[3].y, isNot(q.points[4].y));
  });
}
