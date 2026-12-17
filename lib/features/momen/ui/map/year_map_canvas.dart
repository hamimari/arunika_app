import 'dart:io';
import 'dart:math' as math;

import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/map/map_art.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// The 390 × 1640 grid of design board MtPeta. Every theme uses it.
abstract final class MapLayout {
  static const size = Size(390, 1640);

  /// The 12 stones, birth first.
  static const stops = [
    Offset(195, 1440),
    Offset(92, 1339.2),
    Offset(150, 1238.3),
    Offset(290, 1137.5),
    Offset(300, 1036.7),
    Offset(190, 935.8),
    Offset(88, 835),
    Offset(110, 734.2),
    Offset(250, 633.3),
    Offset(300, 532.5),
    Offset(200, 431.7),
    Offset(95, 330.8),
  ];

  /// One cubic per stone after the first, then one up to the landmark.
  static const _curves = <List<double>>[
    [177.8, 1423.2, 99.5, 1372.8, 92, 1339.2],
    [84.5, 1305.6, 117, 1271.9, 150, 1238.3],
    [183, 1204.7, 265, 1171.1, 290, 1137.5],
    [315, 1103.9, 316.7, 1070.3, 300, 1036.7],
    [283.3, 1003.1, 225.3, 969.4, 190, 935.8],
    [154.7, 902.2, 101.3, 868.6, 88, 835],
    [74.7, 801.4, 83, 767.8, 110, 734.2],
    [137, 700.6, 218.3, 666.9, 250, 633.3],
    [281.7, 599.7, 308.3, 566.1, 300, 532.5],
    [291.7, 498.9, 234.2, 465.3, 200, 431.7],
    [165.8, 398.1, 95.8, 364.4, 95, 330.8],
    [94.2, 297.2, 178.3, 246.8, 195, 230],
  ];

  /// The path from birth through the first [segments] stretches.
  static Path path([int segments = 12]) {
    final p = Path()..moveTo(stops.first.dx, stops.first.dy);
    for (final c in _curves.take(segments)) {
      p.cubicTo(c[0], c[1], c[2], c[3], c[4], c[5]);
    }
    return p;
  }

  /// +1: the pin of a stone sits to its right, -1: to its left.
  static int pinSide(int index) => stops[index].dx < 170 ? 1 : -1;
}

/// Splits a long name at the space nearest its middle.
String twoLines(String name) {
  if (name.length <= 12) return name;
  final spaces = [
    for (var i = 0; i < name.length; i++)
      if (name[i] == ' ') i,
  ];
  if (spaces.isEmpty) return name;
  spaces.sort(
    (a, b) =>
        (a - name.length / 2).abs().compareTo((b - name.length / 2).abs()),
  );
  return name.replaceRange(spaces.first, spaces.first + 1, '\n');
}

class _PathPainter extends CustomPainter {
  final MomenMapTheme theme;
  final int done;
  const _PathPainter(this.theme, this.done);

  Paint _stroke(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..color = c
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final full = MapLayout.path();
    canvas.drawPath(full, _stroke(theme.pathEdge, 40));
    canvas.drawPath(full, _stroke(theme.path, 32));
    if (done > 0)
      canvas.drawPath(MapLayout.path(done), _stroke(theme.pathDone, 32));
    final dash = _stroke(Colors.white, 3);
    for (final m in full.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += 12) {
        canvas.drawPath(m.extractPath(at, at + 2), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.theme != theme || old.done != done;
}

/// One year of age drawn as a path (PRD R9.2 to R9.9).
class YearMapCanvas extends StatefulWidget {
  final YearMap map;
  final MomenMapTheme theme;
  final String childName;
  final MapArtBuilder art;
  final ValueChanged<int> onStop;

  /// Opens Surat untuk anak: from the post box and from an envelope.
  final VoidCallback? onLetters;

  const YearMapCanvas({
    super.key,
    required this.map,
    required this.theme,
    required this.childName,
    required this.onStop,
    this.onLetters,
    this.art = mapArt,
  });

  @override
  State<YearMapCanvas> createState() => _YearMapCanvasState();
}

class _YearMapCanvasState extends State<YearMapCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion
        ..stop()
        ..value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  /// A wave that completes [times] cycles per controller run.
  double _wave(int times, [double phase = 0]) =>
      math.sin((_motion.value * times + phase) * 2 * math.pi);

  Widget _moving(Rect r, Offset Function() offset, Widget child) =>
      Positioned.fromRect(
        rect: r,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (_, c) => Transform.translate(offset: offset(), child: c),
          child: child,
        ),
      );

  /// A full-canvas art layer that sways as a whole. An empty address is a
  /// theme without that layer.
  Widget _layer(String url, Offset Function() offset) => url.isEmpty
      ? const SizedBox.shrink()
      : Positioned.fill(
          child: AnimatedBuilder(
            animation: _motion,
            builder: (_, c) => Transform.translate(offset: offset(), child: c),
            child: RepaintBoundary(
              child: IgnorePointer(child: widget.art(url, 390, 1640)),
            ),
          ),
        );

  String get _title {
    final name = widget.childName;
    return switch (widget.map.year) {
      1 => 'Tahun pertama $name',
      2 => 'Tahun kedua $name',
      final y => 'Tahun ke-$y $name',
    };
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.map;
    final theme = widget.theme;
    final current = map.current;
    final done =
        current?.index ?? (map.stops.last.state == StopState.past ? 12 : 0);
    Widget art(String url, double w, double h) => url.isEmpty
        ? const SizedBox.shrink()
        : IgnorePointer(child: widget.art(url, w, h));

    return FittedBox(
      fit: BoxFit.fitWidth,
      child: SizedBox.fromSize(
        size: MapLayout.size,
        child: ColoredBox(
          color: theme.sky,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: RepaintBoundary(child: art(theme.sceneryUrl, 390, 1640)),
              ),
              _layer(theme.cloudUrl, () => Offset(9 + 9 * _wave(1), 0)),
              _layer(theme.butterflyUrl, () => Offset(0, 3 * _wave(3))),
              Positioned.fill(
                child: CustomPaint(painter: _PathPainter(theme, done)),
              ),
              _layer(theme.balloonsUrl, () => Offset(0, -5 + 5 * _wave(3))),
              Positioned.fill(
                child: RepaintBoundary(
                  child: art(theme.landmarkUrl, 390, 1640),
                ),
              ),
              Positioned(
                top: theme.labelY,
                left: 0,
                right: 0,
                child: Center(
                  child: _label(
                    theme.landmarkLabel,
                    ink: theme.ink,
                    bg: theme.chip,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                top: 16,
                child: _label(_title, ink: theme.ink, bg: theme.chip, size: 14),
              ),
              _postBox(map.sealedLetters),
              for (final s in map.stops) ..._flags(s),
              for (final s in map.stops) ..._letters(s),
              for (final s in map.stops) ..._pin(s),
              for (final s in map.stops) _stone(s),
              if (current != null) ..._avatar(current),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(
    String text, {
    required Color ink,
    Color bg = Colors.white,
    double size = 11,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: reportText(size, color: ink, weight: FontWeight.w700),
    ),
  );

  Widget _stone(MapStop s) {
    final at = MapLayout.stops[s.index];
    final now = s.state == StopState.now;
    final future = s.state == StopState.future;
    final d = now ? 46.0 : 34.0;
    final text = s.index > 0
        ? '${s.index}'
        : widget.map.year == 1
        ? 'Lahir'
        : '${widget.map.year - 1} th';
    final when = s.months == 0 ? 'Lahir' : 'Usia ${s.months} bulan';
    return Positioned(
      left: at.dx - 26,
      top: at.dy - 26,
      width: 52,
      height: 52,
      child: Semantics(
        button: true,
        label: '$when, ${s.entries.length} momen',
        sortKey: OrdinalSortKey(s.index.toDouble()),
        excludeSemantics: true,
        onTap: () => widget.onStop(s.index),
        child: GestureDetector(
          key: ValueKey('stone-${s.index}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onStop(s.index),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (now)
                AnimatedBuilder(
                  animation: _motion,
                  builder: (_, _) {
                    final t = (_motion.value * 6) % 1;
                    return Container(
                      width: d + 20 * t,
                      height: d + 20 * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: MomenColors.brand.withValues(
                          alpha: 0.35 * (1 - t),
                        ),
                      ),
                    );
                  },
                ),
              Container(
                width: d,
                height: d,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: future
                      ? Colors.white
                      : now
                      ? MomenColors.brand
                      : const Color(0xFFE8742F),
                  border: future
                      ? Border.all(color: const Color(0xFFD7CFC4), width: 2)
                      : null,
                  boxShadow: future
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0xFFB04A12),
                            offset: Offset(0, 3),
                          ),
                        ],
                ),
                child: Text(
                  text,
                  style: reportText(
                    s.index == 0 ? 11 : 14,
                    color: future ? const Color(0xFF857A70) : Colors.white,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              if (future)
                const Positioned(
                  right: 2,
                  top: 0,
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.photo_camera_outlined,
                      size: 12,
                      color: Color(0xFF9A8E83),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _pin(MapStop s) {
    final at = MapLayout.stops[s.index];
    final x = at.dx + 63 * MapLayout.pinSide(s.index);
    if (s.entries.isEmpty) {
      if (s.state != StopState.past) return const [];
      return [
        Positioned(
          left: x - 55,
          top: at.dy - 16,
          width: 110,
          child: ExcludeSemantics(
            child: GestureDetector(
              onTap: () => widget.onStop(s.index),
              child: Center(
                child: _label('+ Tambah foto', ink: const Color(0xFF9A4410)),
              ),
            ),
          ),
        ),
      ];
    }
    final cover = s.cover!;
    final title = cover.moment.tag == MomentTag.bulanan
        ? 'Foto bln ${s.months}'
        : cover.moment.body?.title ?? '';
    // A moment with no photo, such as a measurement, is a folded note, so it is
    // never reachable only from the list (PRD R9.4).
    if (cover.photo == null && !cover.locked) {
      return [
        Positioned(
          left: x - 31,
          top: at.dy - 30,
          child: ExcludeSemantics(
            child: GestureDetector(
              key: ValueKey('note-pin-${s.index}'),
              onTap: () => widget.onStop(s.index),
              child: Transform.rotate(
                angle: (s.index.isEven ? -4 : 4) * math.pi / 180,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CustomPaint(
                      size: const Size(62, 50),
                      painter: const _NotePainter(),
                      child: SizedBox(
                        width: 62,
                        height: 50,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 5, 4, 0),
                          child: Text(
                            cover.moment.tag == MomentTag.ukur
                                ? 'Ukur'
                                : 'Catatan',
                            style: reportText(
                              9.5,
                              color: const Color(0xFF8A6400),
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (s.entries.length > 1)
                      Positioned(
                        key: ValueKey('pin-count-${s.index}'),
                        right: -8,
                        top: -8,
                        child: CircleAvatar(
                          radius: 10,
                          backgroundColor: const Color(0xFF231F1C),
                          child: Text(
                            '${s.entries.length}',
                            style: reportText(
                              10,
                              color: Colors.white,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ];
    }
    return [
      Positioned(
        left: x - 33,
        top: at.dy - 42,
        child: ExcludeSemantics(
          child: GestureDetector(
            onTap: () => widget.onStop(s.index),
            child: Transform.rotate(
              angle: (s.index.isEven ? -5 : 5) * math.pi / 180,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 66,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PinPhoto(
                          photo: cover.photo,
                          locked: s.onlyLocked,
                          width: 58,
                          height: 48,
                        ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: reportText(10, weight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  if (s.entries.length > 1)
                    Positioned(
                      key: ValueKey('pin-count-${s.index}'),
                      right: -8,
                      top: -8,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: const Color(0xFF231F1C),
                        child: Text(
                          '${s.entries.length}',
                          style: reportText(
                            10,
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// The post box: the number of sealed letters on it (PRD R9.11).
  Widget _postBox(int sealed) => Positioned(
    left: 22,
    top: 1372,
    width: 60,
    height: 80,
    child: Semantics(
      button: true,
      label: sealed == 0
          ? 'Surat untuk anak'
          : 'Surat untuk anak, $sealed tersegel',
      excludeSemantics: true,
      onTap: widget.onLetters,
      child: GestureDetector(
        key: const ValueKey('post-box'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onLetters,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 25.5,
              top: 50,
              width: 5,
              height: 26,
              child: const ColoredBox(color: Color(0xFF8C6B4F)),
            ),
            Positioned(
              left: 13,
              top: 24,
              width: 30,
              height: 28,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFC0392B),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.only(bottom: 4),
                child: Container(
                  width: 16,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            if (sealed > 0)
              Positioned(
                key: const ValueKey('post-box-count'),
                left: 35,
                top: 7,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: const Color(0xFF231F1C),
                  child: Text(
                    '$sealed',
                    style: reportText(
                      12,
                      color: Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// A sealed envelope on the month a letter opens, a faded open one on the
  /// month it opened. Only the open date is used (PRD R9.11).
  List<Widget> _letters(MapStop s) {
    if (s.letters.isEmpty) return const [];
    final at = MapLayout.stops[s.index];
    final side = MapLayout.pinSide(s.index);
    final hasPin = s.entries.isNotEmpty || s.state == StopState.past;
    // Where the pin would be, or under the stone when the pin is taken.
    final cx = hasPin ? at.dx : at.dx + 51 * side;
    final cy = hasPin ? at.dy + 44 : at.dy - 16;
    final first = s.letters.first;
    final sealed = s.letters.any((l) => l.sealed);
    final label = sealed
        ? 'Buka ${MomenAge.dateLabel(first.openOn)}'
        : 'Dibuka ${MomenAge.dayMonth(first.openOn)}';
    return [
      Positioned(
        left: cx - 55,
        top: cy - 15,
        width: 110,
        child: Semantics(
          button: true,
          label: sealed
              ? 'Surat tersegel, $label'
              : 'Surat sudah dibuka, $label',
          excludeSemantics: true,
          onTap: widget.onLetters,
          child: GestureDetector(
            key: ValueKey('letter-${s.index}'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.onLetters,
            child: Opacity(
              opacity: sealed ? 1 : 0.55,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CustomPaint(
                        size: const Size(42, 30),
                        painter: _EnvelopePainter(open: !sealed),
                      ),
                      if (s.letters.length > 1)
                        Positioned(
                          right: -8,
                          top: -8,
                          child: CircleAvatar(
                            radius: 9,
                            backgroundColor: const Color(0xFF231F1C),
                            child: Text(
                              '${s.letters.length}',
                              style: reportText(
                                10,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  _label(
                    label,
                    ink: const Color(0xFF8A4A10),
                    bg: const Color(0xFFFFF3D1),
                    size: 10.5,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _flags(MapStop s) {
    if (s.flags.isEmpty) return const [];
    final at = MapLayout.stops[s.index];
    // Opposite the pin, else towards the wider side of the map.
    final hasPin = s.entries.isNotEmpty || s.state == StopState.past;
    final side = hasPin ? -MapLayout.pinSide(s.index) : (at.dx < 250 ? 1 : -1);
    final faded = s.state == StopState.future;
    // The name sits under its flag and wraps, so it fits beside any stone.
    final room = (side > 0 ? MapLayout.size.width - at.dx : at.dx) - 24;
    final width = math.min(room, 96.0);
    return [
      for (var i = 0; i < s.flags.length; i++)
        Positioned(
          left: side > 0 ? at.dx + 22 : at.dx - 22 - width,
          width: width,
          top: at.dy - 26 - 48.0 * i,
          child: Opacity(
            opacity: faded ? 0.6 : 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.flag, size: 24, color: Color(0xFFE8742F)),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  // Shrinks rather than break a long word in two.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      twoLines(s.flags[i]),
                      textAlign: TextAlign.center,
                      style: reportText(
                        10,
                        color: const Color(0xFF8A6400),
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _avatar(MapStop s) {
    final at = MapLayout.stops[s.index];
    final right = at.dx < 195;
    final name = widget.childName;
    return [
      _moving(
        Rect.fromLTWH(at.dx - 20, at.dy - 76, 40, 48),
        () => Offset(0, -3 + 3 * _wave(5)),
        IgnorePointer(
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: const Color(0xFFF8DCCB),
                  child: Text(
                    name.isEmpty ? '' : name[0].toUpperCase(),
                    style: reportText(
                      14,
                      color: const Color(0xFF9A4410),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: Colors.white, size: 8),
            ],
          ),
        ),
      ),
      Positioned(
        left: right ? at.dx + 26 : null,
        right: right ? null : MapLayout.size.width - at.dx + 26,
        top: at.dy - 66,
        child: _label(
          '$name di sini · ${s.months} bulan',
          ink: Colors.white,
          bg: const Color(0xFF231F1C),
          size: 12,
        ),
      ),
    ];
  }
}

class _NotePainter extends CustomPainter {
  const _NotePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(0, 5)
      ..arcToPoint(const Offset(5, 0), radius: const Radius.circular(5))
      ..lineTo(50, 0)
      ..lineTo(62, 12)
      ..lineTo(62, 45)
      ..arcToPoint(const Offset(57, 50), radius: const Radius.circular(5))
      ..lineTo(5, 50)
      ..arcToPoint(const Offset(0, 45), radius: const Radius.circular(5))
      ..close();
    canvas.drawShadow(body, const Color(0x33000000), 3, false);
    canvas.drawPath(body, Paint()..color = const Color(0xFFFFF8E8));
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFEBD9B4),
    );
    final line = Paint()..color = const Color(0xFFD9C9A6);
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(8, 20 + 8.0 * i, 34 - 6.0 * i, 3),
          const Radius.circular(1.5),
        ),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_NotePainter old) => false;
}

class _EnvelopePainter extends CustomPainter {
  final bool open;
  const _EnvelopePainter({required this.open});

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(5),
    );
    canvas.drawShadow(Path()..addRRect(r), const Color(0x33000000), 2, false);
    canvas.drawRRect(r, Paint()..color = const Color(0xFFFBE9D2));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFF3C99A),
    );
    final flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, open ? 4 : 15)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(flap, Paint()..color = const Color(0xFFF3C99A));
    if (!open) {
      canvas.drawCircle(
        Offset(size.width / 2, 15),
        7,
        Paint()..color = const Color(0xFFC0392B),
      );
      canvas.drawCircle(
        Offset(size.width / 2, 15),
        3.2,
        Paint()..color = const Color(0xFFE05B4A),
      );
    }
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) => old.open != open;
}

/// A moment's thumbnail, a padlock, or a soft placeholder. A locked photo is
/// never read from disk.
class PinPhoto extends StatelessWidget {
  final MomentMedia? photo;
  final bool locked;
  final double width;
  final double height;
  const PinPhoto({
    super.key,
    required this.photo,
    required this.locked,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    Widget placeholder(IconData icon) => Container(
      width: width,
      height: height,
      color: const Color(0xFFE8EEF4),
      child: Icon(icon, size: 22, color: const Color(0xFF6B6158)),
    );
    if (locked) return placeholder(Icons.lock);
    final path = photo?.thumbPath ?? photo?.localPath;
    if (path == null) return placeholder(Icons.image_outlined);
    return Image.file(
      File(path),
      width: width,
      height: height,
      fit: BoxFit.cover,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
      errorBuilder: (_, _, _) => placeholder(Icons.image_outlined),
    );
  }
}
