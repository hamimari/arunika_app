import 'dart:math';

/// Ramer-Douglas-Peucker.
List<Point<double>> rdp(List<Point<double>> pts, double tolerance) {
  if (pts.length < 3) return pts;
  final first = pts.first, last = pts.last;
  final dx = last.x - first.x, dy = last.y - first.y;
  final length = sqrt(dx * dx + dy * dy);
  var worst = 0.0;
  var at = 0;
  for (var i = 1; i < pts.length - 1; i++) {
    final p = pts[i];
    final d = length == 0
        ? p.distanceTo(first)
        : (dy * p.x - dx * p.y + last.x * first.y - last.y * first.x).abs() /
              length;
    if (d > worst) {
      worst = d;
      at = i;
    }
  }
  if (worst <= tolerance) return [first, last];
  final left = rdp(pts.sublist(0, at + 1), tolerance);
  final right = rdp(pts.sublist(at), tolerance);
  return [...left.sublist(0, left.length - 1), ...right];
}

List<Point<int>> _dedupe(Iterable<Point<int>> pts) {
  final out = <Point<int>>[];
  for (final p in pts) {
    if (out.isEmpty || out.last != p) out.add(p);
  }
  return out;
}

/// A finger stroke in cell units to the 2–30 grid points of a path (R2.5).
List<Point<int>> pathPoints(List<Point<double>> raw, int cols, int rows) {
  var tolerance = 0.6;
  var simple = rdp(raw, tolerance);
  while (simple.length > 30) {
    tolerance *= 1.3;
    simple = rdp(raw, tolerance);
  }
  return _dedupe(
    simple.map(
      (p) => Point(
        p.x.floor().clamp(0, cols - 1),
        p.y.floor().clamp(0, rows - 1),
      ),
    ),
  );
}

/// Moves an end onto another path's end within one cell.
List<Point<int>> snapEnds(List<Point<int>> pts, List<Point<int>> ends) {
  Point<int> snap(Point<int> p) {
    Point<int>? best;
    for (final e in ends) {
      final d = max((e.x - p.x).abs(), (e.y - p.y).abs());
      if (d <= 1 && (best == null || p.distanceTo(e) < p.distanceTo(best))) {
        best = e;
      }
    }
    return best ?? p;
  }

  return _dedupe([
    snap(pts.first),
    ...pts.sublist(1, pts.length - 1),
    snap(pts.last),
  ]);
}

/// A colouring stroke in quarter cells, at most 60 points.
List<Point<int>> strokePoints(List<Point<double>> raw, int cols, int rows) {
  final step = max(1, (raw.length / 60).ceil());
  final picked = [
    for (var i = 0; i < raw.length; i += step) raw[i],
  ];
  if (picked.length < 60 && picked.last != raw.last) picked.add(raw.last);
  return _dedupe(
    picked.map(
      (p) => Point(
        (p.x * 4).round().clamp(0, cols * 4),
        (p.y * 4).round().clamp(0, rows * 4),
      ),
    ),
  );
}
