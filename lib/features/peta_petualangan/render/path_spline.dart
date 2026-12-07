import 'dart:ui';

/// Control points of the Catmull-Rom segment from [p1] to [p2].
(Offset, Offset) catmullRomControls(
  Offset p0,
  Offset p1,
  Offset p2,
  Offset p3,
) => (p1 + (p2 - p0) / 6, p2 - (p3 - p1) / 6);

/// A smooth curve through every point.
Path catmullRomPath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  for (var i = 0; i < points.length - 1; i++) {
    final p0 = points[i == 0 ? 0 : i - 1];
    final p1 = points[i];
    final p2 = points[i + 1];
    final p3 = points[i + 2 < points.length ? i + 2 : points.length - 1];
    final (c1, c2) = catmullRomControls(p0, p1, p2, p3);
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}
