import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/component.dart';
import '../domain/hunt_validator.dart';
import '../domain/map_doc.dart';
import '../domain/raster.dart';
import '../ui/pp_theme.dart';
import 'path_spline.dart';
import 'svg_cache.dart';

/// Items in the order they are painted: lower bottom edge first, so the item
/// nearer the viewer overlaps the one behind.
List<MapItem> depthOrder(MapLayer layer, PackMeta pack) {
  int bottom(MapItem i) {
    final f = Footprint.of(i, pack[i.c]);
    return f.y + f.h;
  }

  final indexed = layer.items.indexed.toList()
    ..sort((a, b) {
      final by = bottom(a.$2).compareTo(bottom(b.$2));
      return by != 0 ? by : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// Cells where a clue may not go (D-SAFE), for the red hatching.
Set<math.Point<int>> unsafeCells(MapDoc doc, MapLayer layer, PackMeta pack) => {
  for (var y = 0; y < doc.rows; y++)
    for (var x = 0; x < doc.cols; x++)
      if (HuntValidator.unsafeNear(layer, pack, x, y) != null) math.Point(x, y),
};

/// The drawing itself: base art, rooms, colouring, paths, items.
class LayerPainter extends CustomPainter {
  final MapDoc doc;
  final MapLayer layer;
  final PackMeta pack;
  final SvgCache svg;

  LayerPainter({
    required this.doc,
    required this.layer,
    required this.pack,
    required this.svg,
  }) : super(repaint: svg);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / doc.cols;
    Offset at(math.Point<int> p) =>
        Offset((p.x + 0.5) * cell, (p.y + 0.5) * cell);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = layer.id == 'luar' ? PpColors.grass : PpColors.floor,
    );
    final base = layer.base == null ? null : svg.picture(layer.base!);
    if (base != null && base.size.width > 0 && base.size.height > 0) {
      canvas.save();
      canvas.scale(
        size.width / base.size.width,
        size.height / base.size.height,
      );
      canvas.drawPicture(base.picture);
      canvas.restore();
    }

    for (final r in layer.rooms) {
      final rect = Rect.fromLTWH(
        r.x * cell,
        r.y * cell,
        r.w * cell,
        r.h * cell,
      );
      canvas.drawRect(
        rect.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFB08050),
      );
    }

    for (final s in layer.strokes) {
      canvas.drawPath(
        catmullRomPath([
          for (final p in s.pts) Offset(p.x * cell / 4, p.y * cell / 4),
        ]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s.width * cell * 0.25
          ..color = PpColors.palette[s.color % PpColors.palette.length]
              .withValues(alpha: 0.75),
      );
    }

    for (final p in layer.paths) {
      final meta = pack[p.c];
      final curve = catmullRomPath([for (final q in p.pts) at(q)]);
      final (edge, fill) = switch (p.c) {
        'jalan_raya' => (const Color(0xFF4A4A4A), const Color(0xFF8C8C8C)),
        'pagar' => (const Color(0xFF6B4423), const Color(0xFFC89A6A)),
        _ => (const Color(0xFFB89A6A), const Color(0xFFEAD7AE)),
      };
      final width = cell * (meta?.unsafe == true ? 0.9 : 0.6);
      for (final (color, w) in [(edge, width), (fill, width * 0.7)]) {
        canvas.drawPath(
          curve,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w
            ..color = color,
        );
      }
    }

    for (final item in depthOrder(layer, pack)) {
      paintItem(canvas, item, cell);
    }
  }

  void paintItem(Canvas canvas, MapItem item, double cell) {
    final meta = pack[item.c];
    final foot = Footprint.of(item, meta);
    final rect = Rect.fromLTWH(
      foot.x * cell,
      foot.y * cell,
      foot.w * cell,
      foot.h * cell,
    );
    final info = svg.picture(item.c);
    if (info == null || info.size.width <= 0 || info.size.height <= 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(4)),
        Paint()..color = const Color(0xFFBDBDBD),
      );
      return;
    }
    // Unrotated size of the artwork, turned about the footprint's centre.
    final turned = item.rot == 90 || item.rot == 270;
    final w = turned ? rect.height : rect.width;
    final h = turned ? rect.width : rect.height;
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(item.rot * math.pi / 180);
    canvas.translate(-w / 2, -h / 2);
    canvas.scale(w / info.size.width, h / info.size.height);
    canvas.drawPicture(info.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LayerPainter old) =>
      !identical(old.layer, layer) ||
      !identical(old.pack, pack) ||
      !identical(old.svg, svg);
}

/// A numbered pin the editor shows.
class MapPin {
  final int x;
  final int y;
  final String label;
  final bool selected;
  final bool warning;

  const MapPin({
    required this.x,
    required this.y,
    required this.label,
    this.selected = false,
    this.warning = false,
  });
}

/// Hatching, highlight, pins, found ticks and the avatar, above the drawing.
class OverlayPainter extends CustomPainter {
  final int cols;
  final Set<math.Point<int>> hatched;
  final Footprint? highlight;
  final List<MapPin> pins;
  final List<math.Point<int>> found;
  final math.Point<int>? avatar;
  final List<Offset> inProgress;

  OverlayPainter({
    required this.cols,
    this.hatched = const {},
    this.highlight,
    this.pins = const [],
    this.found = const [],
    this.avatar,
    this.inProgress = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / cols;
    Offset centre(int x, int y) => Offset((x + 0.5) * cell, (y + 0.5) * cell);

    final hatch = Paint()
      ..color = PpColors.unsafe.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    for (final c in hatched) {
      final r = Rect.fromLTWH(c.x * cell, c.y * cell, cell, cell);
      canvas.drawLine(r.bottomLeft, r.topRight, hatch);
      canvas.drawLine(r.centerLeft, r.topCenter, hatch);
      canvas.drawLine(r.bottomCenter, r.centerRight, hatch);
    }

    final h = highlight;
    if (h != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(h.x * cell, h.y * cell, h.w * cell, h.h * cell),
          const Radius.circular(6),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = PpColors.primary,
      );
    }

    if (inProgress.length > 1) {
      canvas.drawPath(
        catmullRomPath([for (final p in inProgress) p * cell]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4
          ..color = PpColors.primary,
      );
    }

    for (final pin in pins) {
      final o = centre(pin.x, pin.y);
      canvas.drawCircle(
        o,
        cell * (pin.selected ? 0.75 : 0.6),
        Paint()..color = pin.warning ? PpColors.unsafe : PpColors.primary,
      );
      _text(canvas, pin.label, o, cell * 0.7);
    }

    for (final f in found) {
      final o = centre(f.x, f.y);
      canvas.drawCircle(o, cell * 0.55, Paint()..color = PpColors.found);
      _text(canvas, '✓', o, cell * 0.75);
    }

    final a = avatar;
    if (a != null) {
      final o = centre(a.x, a.y) - Offset(0, cell * 0.8);
      canvas.drawCircle(o, cell * 0.6, Paint()..color = Colors.white);
      canvas.drawCircle(o, cell * 0.45, Paint()..color = PpColors.child);
    }
  }

  void _text(Canvas canvas, String text, Offset at, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(OverlayPainter old) => true;
}
