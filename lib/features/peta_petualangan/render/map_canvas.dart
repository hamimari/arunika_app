import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../domain/component.dart';
import '../domain/map_doc.dart';
import '../domain/raster.dart';
import '../ui/pp_theme.dart';
import 'layer_painter.dart';
import 'svg_cache.dart';

export 'layer_painter.dart' show MapPin, depthOrder, unsafeCells;

/// Rendering switches.
class PpRender {
  /// Fallback for slow phones (A5.2): each layer is drawn once into an image
  /// and only the overlays repaint. Off until the device spike says otherwise.
  static bool rasterLayers = false;
}

/// One layer of a map. Only the active layer is ever built or painted.
///
/// During play it is given the found cells and the avatar only, so hidden clue
/// positions cannot be painted or read by a screen reader (R4.1).
class MapCanvas extends StatefulWidget {
  final MapDoc doc;
  final String layerId;
  final PackMeta pack;
  final SvgCache svg;

  final List<MapPin> pins;
  final List<math.Point<int>> found;
  final math.Point<int>? avatar;
  final Set<math.Point<int>> hatched;
  final String? highlightItem;

  /// Draws freehand when set: points arrive in cell units.
  final bool drawing;
  final void Function(List<Offset> cells)? onDrawn;
  final void Function(int x, int y)? onTapCell;
  final void Function(MapItem item, int x, int y)? onMoveItem;
  final VoidCallback? onMoveStart;
  final VoidCallback? onMoveEnd;
  final void Function(MapRoom room)? onTapRoom;
  final void Function(MapItem item)? onEnter;

  const MapCanvas({
    super.key,
    required this.doc,
    required this.layerId,
    required this.pack,
    required this.svg,
    this.pins = const [],
    this.found = const [],
    this.avatar,
    this.hatched = const {},
    this.highlightItem,
    this.drawing = false,
    this.onDrawn,
    this.onTapCell,
    this.onMoveItem,
    this.onMoveStart,
    this.onMoveEnd,
    this.onTapRoom,
    this.onEnter,
  });

  static const doorLabelInside = 'Pintu depan → halaman';

  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> {
  final _stroke = <Offset>[];
  MapItem? _dragging;

  @override
  void initState() {
    super.initState();
    _loadArt();
    widget.svg.addListener(_onArt);
  }

  @override
  void didUpdateWidget(MapCanvas old) {
    super.didUpdateWidget(old);
    if (!identical(old.svg, widget.svg)) {
      old.svg.removeListener(_onArt);
      widget.svg.addListener(_onArt);
    }
    _loadArt();
  }

  @override
  void dispose() {
    widget.svg.removeListener(_onArt);
    _raster?.dispose();
    super.dispose();
  }

  void _onArt() {
    _rasterKey = null;
    if (mounted) setState(() {});
  }

  MapLayer? get _layer => widget.doc.layer(widget.layerId);

  void _loadArt() {
    final layer = _layer;
    if (layer == null) return;
    widget.svg.load([
      if (layer.base != null) layer.base!,
      for (final i in layer.items) i.c,
    ]);
  }

  ui.Image? _raster;
  Object? _rasterKey;

  Widget _drawing(MapLayer layer, Size size) {
    final painter = LayerPainter(
      doc: widget.doc,
      layer: layer,
      pack: widget.pack,
      svg: widget.svg,
    );
    if (!PpRender.rasterLayers) {
      return CustomPaint(size: size, painter: painter);
    }
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final key = (layer, size, ratio);
    if (_rasterKey != key) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(ratio);
      painter.paint(canvas, size);
      final picture = recorder.endRecording();
      _raster?.dispose();
      _raster = picture.toImageSync(
        (size.width * ratio).ceil(),
        (size.height * ratio).ceil(),
      );
      picture.dispose();
      _rasterKey = key;
    }
    return RawImage(
      image: _raster,
      width: size.width,
      height: size.height,
      fit: BoxFit.fill,
    );
  }

  /// The topmost item under a touch, allowing a finger's width of slack.
  MapItem? _itemAt(Offset local, double cell) {
    final slack = math.max(0.0, 22 - cell / 2);
    for (final item in depthOrder(_layer!, widget.pack).reversed) {
      final f = Footprint.of(item, widget.pack[item.c]);
      final rect = Rect.fromLTWH(
        f.x * cell,
        f.y * cell,
        f.w * cell,
        f.h * cell,
      ).inflate(slack);
      if (rect.contains(local)) return item;
    }
    return null;
  }

  math.Point<int> _cell(Offset local, double cell) => math.Point(
    (local.dx / cell).floor().clamp(0, widget.doc.cols - 1),
    (local.dy / cell).floor().clamp(0, widget.doc.rows - 1),
  );

  String _roomName(MapLayer layer, int x, int y) {
    for (final r in layer.rooms) {
      if (r.contains(x, y)) return r.name;
    }
    return layer.id == 'dalam' ? 'Dalam rumah' : 'Halaman';
  }

  @override
  Widget build(BuildContext context) {
    final layer = _layer;
    if (layer == null) return const SizedBox.shrink();
    return Center(
      child: AspectRatio(
        aspectRatio: widget.doc.cols / widget.doc.rows,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final cell = size.width / widget.doc.cols;
            return _gestures(layer, cell, _stack(layer, size, cell));
          },
        ),
      ),
    );
  }

  Widget _gestures(MapLayer layer, double cell, Widget child) {
    final drawing = widget.drawing && widget.onDrawn != null;
    final canMove = !drawing && widget.onMoveItem != null;
    return GestureDetector(
      key: const ValueKey('pp-map'),
      behavior: HitTestBehavior.opaque,
      // Where the finger went down, not where the drag was recognised, which
      // can already be past a small item.
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: widget.onTapCell == null
          ? null
          : (d) {
              final at = _cell(d.localPosition, cell);
              widget.onTapCell!(at.x, at.y);
            },
      onPanStart: !drawing && !canMove
          ? null
          : (d) {
              if (drawing) {
                setState(() {
                  _stroke
                    ..clear()
                    ..add(d.localPosition / cell);
                });
              } else {
                _dragging = _itemAt(d.localPosition, cell);
                if (_dragging != null) widget.onMoveStart?.call();
              }
            },
      onPanUpdate: !drawing && !canMove
          ? null
          : (d) {
              if (drawing) {
                setState(() => _stroke.add(d.localPosition / cell));
              } else if (_dragging != null) {
                final at = _cell(d.localPosition, cell);
                widget.onMoveItem!(_dragging!, at.x, at.y);
              }
            },
      onPanEnd: !drawing && !canMove
          ? null
          : (_) {
              if (_dragging != null) widget.onMoveEnd?.call();
              _dragging = null;
              if (drawing && _stroke.length > 1) {
                widget.onDrawn!(List.of(_stroke));
              }
              setState(_stroke.clear);
            },
      child: child,
    );
  }

  Widget _stack(MapLayer layer, Size size, double cell) {
    Footprint? highlight;
    for (final i in layer.items) {
      if (i.id == widget.highlightItem) {
        highlight = Footprint.of(i, widget.pack[i.c]);
      }
    }
    Widget place(double x, double y, Widget child) =>
        Positioned(left: x * cell, top: y * cell, child: child);

    final chip = ppText(math.max(8, cell * 0.5), weight: FontWeight.w600);
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        _drawing(layer, size),
        CustomPaint(
          size: size,
          painter: OverlayPainter(
            cols: widget.doc.cols,
            hatched: widget.hatched,
            highlight: highlight,
            pins: widget.pins,
            found: widget.found,
            avatar: widget.avatar,
            inProgress: List.of(_stroke),
          ),
        ),
        // One semantics node per item, pin and tick.
        for (final item in layer.items)
          if (Footprint.of(item, widget.pack[item.c]) case final f)
            Positioned(
              left: f.x * cell,
              top: f.y * cell,
              width: f.w * cell,
              height: f.h * cell,
              child: Semantics(
                label:
                    '${widget.pack[item.c]?.label ?? item.c}, ${_roomName(layer, f.x, f.y)}',
                child: const SizedBox.expand(),
              ),
            ),
        for (final pin in widget.pins)
          Positioned(
            left: pin.x * cell,
            top: pin.y * cell,
            width: cell,
            height: cell,
            child: Semantics(
              label: 'Titik ${pin.label}, ${_roomName(layer, pin.x, pin.y)}',
              child: const SizedBox.expand(),
            ),
          ),
        for (final (i, f) in widget.found.indexed)
          Positioned(
            left: f.x * cell,
            top: f.y * cell,
            width: cell,
            height: cell,
            child: Semantics(
              label: 'Sudah ditemukan ${i + 1}',
              child: const SizedBox.expand(),
            ),
          ),
        for (final r in layer.rooms)
          place(
            r.x + 0.2,
            r.y + 0.1,
            GestureDetector(
              onTap: widget.onTapRoom == null
                  ? null
                  : () => widget.onTapRoom!(r),
              child: Container(
                constraints: widget.onTapRoom == null
                    ? null
                    : const BoxConstraints(minHeight: 44, minWidth: 44),
                alignment: Alignment.topLeft,
                child: Text(r.name, style: chip),
              ),
            ),
          ),
        for (final l in layer.labels)
          place(
            l.x.toDouble(),
            l.y.toDouble(),
            IgnorePointer(child: Text(l.text, style: chip)),
          ),
        if (layer.id == 'dalam')
          for (final door in widget.doc.doors)
            if (door.endOn('dalam') case final end?)
              Positioned(
                left: math.min(end.x * cell, size.width * 0.45),
                top: math.min(end.y * cell, size.height - cell * 1.4),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: PpColors.tint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(MapCanvas.doorLabelInside, style: chip),
                    ),
                  ),
                ),
              ),
        if (widget.onEnter != null)
          for (final item in layer.items)
            if (widget.pack[item.c]?.linksLayer == true)
              Positioned(
                left: item.x * cell,
                top: math.max(0, item.y * cell - 22),
                child: Semantics(
                  button: true,
                  label: 'Masuk ke dalam',
                  child: GestureDetector(
                    onTap: () => widget.onEnter!(item),
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 56,
                        minHeight: 44,
                      ),
                      alignment: Alignment.center,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: PpColors.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            'Masuk',
                            style: ppText(
                              11,
                              weight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}
