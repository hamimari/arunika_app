import 'dart:ui';

import 'package:arunika_app/features/peta_petualangan/render/path_spline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('control points of a straight line stay on it', () {
    final (c1, c2) = catmullRomControls(
      const Offset(0, 0),
      const Offset(6, 0),
      const Offset(12, 0),
      const Offset(18, 0),
    );
    expect(c1, const Offset(8, 0));
    expect(c2, const Offset(10, 0));
  });

  test('the curve passes through every point', () {
    const points = [Offset(0, 0), Offset(10, 5), Offset(20, 0)];
    final metric = catmullRomPath(points).computeMetrics().single;
    expect(metric.getTangentForOffset(0)!.position, points.first);
    final end = metric.getTangentForOffset(metric.length)!.position;
    expect(end.dx, closeTo(20, 0.01));
    expect(end.dy, closeTo(0, 0.01));
    var nearest = double.infinity;
    for (var d = 0.0; d <= metric.length; d += 0.05) {
      final p = metric.getTangentForOffset(d)!.position;
      nearest = (p - points[1]).distance < nearest
          ? (p - points[1]).distance
          : nearest;
    }
    expect(nearest, lessThan(0.1));
  });

  test('no points make an empty path', () {
    expect(catmullRomPath(const []).computeMetrics(), isEmpty);
  });
}
