import 'dart:math';

import 'component.dart';
import 'layer.dart';

/// Grid geometry shared with the Go validator (design D-DOC, D-SAFE).
class Footprint {
  final int x;
  final int y;
  final int w;
  final int h;

  const Footprint(this.x, this.y, this.w, this.h);

  factory Footprint.of(MapItem item, ComponentMeta? meta) =>
      Footprint.at(item.x, item.y, meta, item.rot);

  factory Footprint.at(int x, int y, ComponentMeta? meta, [int rot = 0]) {
    var w = meta?.w ?? 1;
    var h = meta?.h ?? 1;
    if (rot == 90 || rot == 270) {
      final t = w;
      w = h;
      h = t;
    }
    return Footprint(x, y, w, h);
  }

  int get area => w * h;

  bool contains(int cx, int cy) =>
      cx >= x && cx < x + w && cy >= y && cy < y + h;

  bool overlaps(Footprint o) =>
      x < o.x + o.w && o.x < x + w && y < o.y + o.h && o.y < y + h;

  bool inGrid(int cols, int rows) =>
      x >= 0 && y >= 0 && x + w <= cols && y + h <= rows;

  /// Chebyshev distance from the cell to the nearest footprint cell.
  int distance(int cx, int cy) {
    final dx = cx < x ? x - cx : (cx > x + w - 1 ? cx - (x + w - 1) : 0);
    final dy = cy < y ? y - cy : (cy > y + h - 1 ? cy - (y + h - 1) : 0);
    return max(dx, dy);
  }

  List<Point<int>> get cells => [
    for (var cy = y; cy < y + h; cy++)
      for (var cx = x; cx < x + w; cx++) Point(cx, cy),
  ];
}

int chebyshev(int ax, int ay, int bx, int by) =>
    max((ax - bx).abs(), (ay - by).abs());

/// The integer line algorithm of design D-DOC, both endpoints included.
List<Point<int>> lineCells(Point<int> from, Point<int> to) {
  var x0 = from.x, y0 = from.y;
  final x1 = to.x, y1 = to.y;
  final dx = (x1 - x0).abs(), sx = x0 < x1 ? 1 : -1;
  final dy = -(y1 - y0).abs(), sy = y0 < y1 ? 1 : -1;
  var err = dx + dy;
  final out = <Point<int>>[];
  while (true) {
    out.add(Point(x0, y0));
    if (x0 == x1 && y0 == y1) break;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x0 += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y0 += sy;
    }
  }
  return out;
}

/// Union of the cells of every segment of a path.
Set<Point<int>> pathCells(List<Point<int>> pts) {
  if (pts.length == 1) return {pts.first};
  return {
    for (var i = 1; i < pts.length; i++) ...lineCells(pts[i - 1], pts[i]),
  };
}
