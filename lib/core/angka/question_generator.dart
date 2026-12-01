import 'package:arunika_app/core/angka/prng.dart';
import 'package:equatable/equatable.dart';

/// Belajar Angka "Hitung Benda" question generator — a line-for-line port of
/// the backend's `angkagen` package. Questions are never downloaded: a
/// session's seed, its level settings and its snapshots (objects, distractor
/// objects, weak counts) regenerate them, here and on the server that scores
/// them. test/fixtures/angka_generator_golden.json pins the two together.
class AngkaGenerator {
  /// The logical box pictures are placed in; the UI scales it to fit.
  static const areaWidth = 320;
  static const areaHeight = 240;

  /// Minimum free space between two scattered pictures.
  static const gap = 12;

  /// Candidates per picture before scatter falls back to a jittered grid.
  static const scatterTries = 30;

  /// Space between pictures in row layouts, and the margin on each side.
  static const rowGap = 8;
  static const margin = 8;

  /// How many of the smallest counts lead when easy-first is on.
  static const easyFirstCount = 3;

  static const tenFrameCell = 40;
  static const tenFrameGap = 4;
  static const tenFrameSpace = 16;

  static const layoutRow = 'row';
  static const layoutDice = 'dice';
  static const layoutTwoRows = 'two_rows';
  static const layoutScatter = 'scatter';
  static const layoutCircle = 'circle';
  static const layoutTenFrame = 'ten_frame';
  static const layoutMixed = 'mixed';

  /// v1's name for [layoutRow].
  static const layoutRowsV1 = 'rows';

  static const layouts = [
    layoutRow,
    layoutDice,
    layoutTwoRows,
    layoutScatter,
    layoutCircle,
    layoutTenFrame,
    layoutMixed,
  ];

  static String normalizeLayout(String l) => l == layoutRowsV1 ? layoutRow : l;

  /// Largest picture side for a question showing [n] pictures in total.
  static int pictureSize(int n) {
    if (n <= 3) return 64;
    if (n <= 5) return 56;
    if (n <= 10) return 44;
    if (n <= 15) return 34;
    return 28;
  }

  /// The three answers offered on a pick-from-3 level.
  static List<int> pickOptions(int count) =>
      count <= 1 ? const [1, 2, 3] : [count - 1, count, count + 1];

  static int maxReview(int n) {
    if (n <= easyFirstCount) return 0;
    final m = (n - easyFirstCount) ~/ 2;
    return m > 5 ? 5 : m;
  }

  static int weakLimit(int questions) => (3 * questions + 9) ~/ 10;

  /// [count] questions. The PRNG is used in a fixed order: the main bag, the
  /// review bag, then per question its object, on mixed levels its
  /// distractor count and object, and its positions.
  static List<AngkaQuestion> generate({
    required int min,
    required int max,
    required int count,
    required List<String> objectIds,
    required String layout,
    required int seed,
    List<String> distractorIds = const [],
    int distractorMin = 0,
    int distractorMax = 0,
    int reviewCount = 0,
    int reviewMin = 0,
    int reviewMax = 0,
    bool easyFirst = false,
    List<int> weak = const [],
  }) {
    final r = Mulberry32(seed);
    final specs = _counts(
      r,
      min: min,
      max: max,
      count: count,
      reviewCount: reviewCount,
      reviewMin: reviewMin,
      reviewMax: reviewMax,
      easyFirst: easyFirst,
      weak: weak,
    );
    final lay = normalizeLayout(layout);
    final out = <AngkaQuestion>[];
    var prev = -1;
    for (final s in specs) {
      var object = '';
      if (objectIds.isNotEmpty) {
        var idx = r.intn(objectIds.length);
        if (idx == prev && objectIds.length > 1) {
          idx = (idx + 1) % objectIds.length;
        }
        prev = idx;
        object = objectIds[idx];
      }
      var d = 0;
      var distractor = '';
      if (lay == layoutMixed &&
          distractorIds.isNotEmpty &&
          distractorMin >= 0 &&
          distractorMax >= distractorMin) {
        d = distractorMin + r.intn(distractorMax - distractorMin + 1);
        var idx = r.intn(distractorIds.length);
        if (distractorIds[idx] == object && distractorIds.length > 1) {
          idx = (idx + 1) % distractorIds.length;
        }
        if (d > 0) distractor = distractorIds[idx];
      }
      out.add(
        _place(
          r,
          count: s.$1,
          review: s.$2,
          objectId: object,
          layout: lay,
          distractorId: distractor,
          d: d,
        ),
      );
    }
    return out;
  }

  static List<(int, bool)> _counts(
    Mulberry32 r, {
    required int min,
    required int max,
    required int count,
    required int reviewCount,
    required int reviewMin,
    required int reviewMax,
    required bool easyFirst,
    required List<int> weak,
  }) {
    var review = reviewCount;
    if (reviewMin < 1 || reviewMax < reviewMin) review = 0;
    if (review > count - 1) review = count - 1;
    if (review < 0) review = 0;
    final main = count - review;
    var bag = _fillBag(r, min, max, main);
    bag = _applyWeak(bag, weak, min, max, weakLimit(main));
    if (easyFirst) bag = _easyFront(bag);
    bag = _spreadRepeats(bag);
    var rv = <int>[];
    if (review > 0) {
      rv = _spreadRepeats(_fillBag(r, reviewMin, reviewMax, review));
    }
    final base = easyFirstCount > bag.length ? bag.length : easyFirstCount;
    final span = bag.length - base;
    final at = List<int>.filled(rv.length, 0);
    for (var k = 0; k < rv.length; k++) {
      at[k] = base + (k + 1) * span ~/ (rv.length + 1);
      if (k > 0 && at[k] <= at[k - 1]) at[k] = at[k - 1] + 1;
      if (at[k] > bag.length) at[k] = bag.length;
    }
    final out = <(int, bool)>[];
    var k = 0;
    for (var i = 0; i <= bag.length; i++) {
      while (k < rv.length && at[k] == i) {
        out.add((rv[k], true));
        k++;
      }
      if (i < bag.length) out.add((bag[i], false));
    }
    return out;
  }

  static List<int> _fillBag(Mulberry32 r, int min, int max, int n) {
    if (n <= 0 || max < min) return <int>[];
    final span = max - min + 1;
    final full = [for (var i = 0; i < span; i++) min + i];
    final bag = <int>[];
    for (var c = 0; c < n ~/ span; c++) {
      bag.addAll(full);
    }
    final rem = n % span;
    if (rem > 0) {
      final extra = [...full];
      r.shuffle(extra);
      bag.addAll(extra.take(rem));
    }
    r.shuffle(bag);
    return bag;
  }

  static List<int> _applyWeak(
    List<int> bag,
    List<int> weak,
    int min,
    int max,
    int limit,
  ) {
    final ws = <int>[];
    final isWeak = <int>{};
    for (final w in weak) {
      if (w >= min && w <= max && isWeak.add(w)) ws.add(w);
    }
    if (ws.isEmpty) return bag;
    final out = [...bag];
    for (var k = 0; k < limit; k++) {
      final seen = <int, int>{};
      for (final v in out) {
        seen[v] = (seen[v] ?? 0) + 1;
      }
      var at = -1;
      for (var i = out.length - 1; i >= 0; i--) {
        if (!isWeak.contains(out[i]) && seen[out[i]]! > 1) {
          at = i;
          break;
        }
      }
      final w = ws[k % ws.length];
      if (at < 0 || 2 * ((seen[w] ?? 0) + 1) > out.length) break;
      out[at] = w;
    }
    return out;
  }

  /// Moves [easyFirstCount] small values to the front: each step takes the
  /// smallest remaining value that differs from the one before it.
  static List<int> _easyFront(List<int> bag) {
    final n = easyFirstCount > bag.length ? bag.length : easyFirstCount;
    final taken = List<bool>.filled(bag.length, false);
    final out = <int>[];
    for (var k = 0; k < n; k++) {
      var best = -1, any = -1;
      for (var i = 0; i < bag.length; i++) {
        if (taken[i]) continue;
        final v = bag[i];
        if (any < 0 || v < bag[any]) any = i;
        if ((k == 0 || v != out[k - 1]) && (best < 0 || v < bag[best])) {
          best = i;
        }
      }
      if (best < 0) best = any;
      taken[best] = true;
      out.add(bag[best]);
    }
    for (var i = 0; i < bag.length; i++) {
      if (!taken[i]) out.add(bag[i]);
    }
    return out;
  }

  /// Re-reads [bag] in order, each step taking the first remaining value that
  /// differs from the previous one — unless one value fills more than half
  /// of what remains, which must then go next.
  static List<int> _spreadRepeats(List<int> bag) {
    final rest = [...bag];
    final out = <int>[];
    while (rest.isNotEmpty) {
      final counts = <int, int>{};
      for (final v in rest) {
        counts[v] = (counts[v] ?? 0) + 1;
      }
      var pick = -1;
      for (var i = 0; i < rest.length; i++) {
        if (counts[rest[i]]! * 2 > rest.length) {
          pick = i;
          break;
        }
      }
      if (pick < 0) {
        pick = 0;
        for (var i = 0; i < rest.length; i++) {
          if (out.isEmpty || rest[i] != out.last) {
            pick = i;
            break;
          }
        }
      }
      out.add(rest.removeAt(pick));
    }
    return out;
  }

  static AngkaQuestion _place(
    Mulberry32 r, {
    required int count,
    required bool review,
    required String objectId,
    required String layout,
    required String distractorId,
    required int d,
  }) {
    final n = count;
    final t = n + d;
    var size = pictureSize(t);
    var lay = layout;
    var points = <AngkaPoint>[];
    var distractors = <AngkaPoint>[];
    var cells = <AngkaPoint>[];
    switch (layout) {
      case layoutRow:
        (size, points) = _rowLayout(size, n);
      case layoutTwoRows:
        (size, points) = _leftRows(size, n, n > 10 ? 10 : 5);
      case layoutDice:
        if (n > 6) {
          (size, points) = _rowLayout(size, n);
        } else {
          points = _dice(n, size);
        }
      case layoutCircle:
        points = _circle(n, size);
      case layoutTenFrame:
        cells = tenFrameCells();
        size = tenFrameCell - 8;
        points = cells.sublist(0, n.clamp(0, cells.length));
      case layoutMixed:
        final placed = _scatterOrGrid(r, t, size);
        size = placed.$1;
        final order = [for (var i = 0; i < t; i++) i];
        r.shuffle(order);
        final isDistractor = List<bool>.filled(t, false);
        for (final i in order.take(d)) {
          isDistractor[i] = true;
        }
        for (var i = 0; i < placed.$2.length; i++) {
          (isDistractor[i] ? distractors : points).add(placed.$2[i]);
        }
      default:
        lay = layoutScatter;
        final placed = _scatterOrGrid(r, n, size);
        size = placed.$1;
        points = placed.$2;
    }
    return AngkaQuestion(
      count: n,
      objectId: objectId,
      size: size,
      layout: lay,
      points: points,
      distractorId: distractorId,
      distractorPoints: distractors,
      cells: cells,
      review: review,
    );
  }

  static int _fitSize(int max, int Function(int) width) {
    var s = max;
    while (s > 8 && width(s) > areaWidth - 2 * margin) {
      s--;
    }
    return s;
  }

  static (int, List<AngkaPoint>) _rowLayout(int max, int n) {
    final lens = n > 5 ? [(n + 1) ~/ 2, n ~/ 2] : [n];
    final widest = lens[0];
    final size = _fitSize(max, (s) => widest * s + (widest - 1) * rowGap);
    final height = lens.length * size + (lens.length - 1) * gap;
    var y = (areaHeight - height) ~/ 2 + size ~/ 2;
    final pts = <AngkaPoint>[];
    for (final k in lens) {
      final width = k * size + (k - 1) * rowGap;
      final x = (areaWidth - width) ~/ 2 + size ~/ 2;
      for (var i = 0; i < k; i++) {
        pts.add(AngkaPoint(x + i * (size + rowGap), y));
      }
      y += size + gap;
    }
    return (size, pts);
  }

  static (int, List<AngkaPoint>) _leftRows(int max, int n, int per) {
    final groups = (per - 1) ~/ 5;
    final size = _fitSize(
      max,
      (s) => per * s + (per - 1) * rowGap + groups * (s ~/ 2),
    );
    var lines = (n + per - 1) ~/ per;
    if (lines < 1) lines = 1;
    final width = per * size + (per - 1) * rowGap + groups * (size ~/ 2);
    final height = lines * size + (lines - 1) * gap;
    final x0 = (areaWidth - width) ~/ 2 + size ~/ 2;
    var y = (areaHeight - height) ~/ 2 + size ~/ 2;
    final pts = <AngkaPoint>[];
    for (var i = 0; i < n; i++) {
      final col = i % per;
      if (col == 0 && i > 0) y += size + gap;
      pts.add(
        AngkaPoint(x0 + col * (size + rowGap) + (col ~/ 5) * (size ~/ 2), y),
      );
    }
    return (size, pts);
  }

  static const _dicePips = [
    <List<int>>[],
    [
      [1, 1],
    ],
    [
      [0, 0],
      [2, 2],
    ],
    [
      [0, 0],
      [1, 1],
      [2, 2],
    ],
    [
      [0, 0],
      [2, 0],
      [0, 2],
      [2, 2],
    ],
    [
      [0, 0],
      [2, 0],
      [1, 1],
      [0, 2],
      [2, 2],
    ],
    [
      [0, 0],
      [2, 0],
      [0, 1],
      [2, 1],
      [0, 2],
      [2, 2],
    ],
  ];

  static List<AngkaPoint> _dice(int n, int size) {
    final step = size + 16;
    final box = 2 * step + size;
    final ox = (areaWidth - box) ~/ 2 + size ~/ 2;
    final oy = (areaHeight - box) ~/ 2 + size ~/ 2;
    return [
      for (final c in _dicePips[n.clamp(0, 6)])
        AngkaPoint(ox + c[0] * step, oy + c[1] * step),
    ];
  }

  /// round(1000 × cos(5° × i)) for i = 0..18.
  static const _cos5 = [
    1000, 996, 985, 966, 940, 906, 866, 819, 766, 707, //
    643, 574, 500, 423, 342, 259, 174, 87, 0,
  ];

  /// 1000 × cos(5° × a), for any a.
  static int cosStep(int a) {
    a = ((a % 72) + 72) % 72;
    if (a <= 18) return _cos5[a];
    if (a <= 36) return -_cos5[36 - a];
    if (a <= 54) return -_cos5[a - 36];
    return _cos5[72 - a];
  }

  static List<AngkaPoint> _circle(int n, int size) {
    const cx = areaWidth ~/ 2, cy = areaHeight ~/ 2;
    if (n <= 1) return n == 1 ? [const AngkaPoint(cx, cy)] : [];
    const side = areaHeight < areaWidth ? areaHeight : areaWidth;
    final radius = side ~/ 2 - size ~/ 2 - 8;
    return [
      for (var k = 0; k < n; k++)
        AngkaPoint(
          cx + radius * cosStep((k * 72 + n ~/ 2) ~/ n + 54) ~/ 1000,
          cy - radius * cosStep((k * 72 + n ~/ 2) ~/ n) ~/ 1000,
        ),
    ];
  }

  /// Centres of two stacked 2 × 5 frames, row by row.
  static List<AngkaPoint> tenFrameCells() {
    const fw = 5 * tenFrameCell + 4 * tenFrameGap;
    const fh = 2 * tenFrameCell + tenFrameGap;
    const ox = (areaWidth - fw) ~/ 2 + tenFrameCell ~/ 2;
    const oy = (areaHeight - (2 * fh + tenFrameSpace)) ~/ 2 + tenFrameCell ~/ 2;
    return [
      for (var f = 0; f < 2; f++)
        for (var i = 0; i < 10; i++)
          AngkaPoint(
            ox + (i % 5) * (tenFrameCell + tenFrameGap),
            oy + f * (fh + tenFrameSpace) + (i ~/ 5) * (tenFrameCell + tenFrameGap),
          ),
    ];
  }

  static (int, List<AngkaPoint>) _scatterOrGrid(Mulberry32 r, int t, int size) {
    final pts = _scatter(r, t, size);
    if (pts != null) return (size, pts);
    return _jitterGrid(r, t, size);
  }

  static List<AngkaPoint>? _scatter(Mulberry32 r, int n, int size) {
    final minDist = (size + gap) * (size + gap);
    final half = size ~/ 2;
    final pts = <AngkaPoint>[];
    for (var k = 0; k < n; k++) {
      var placed = false;
      for (var t = 0; t < scatterTries; t++) {
        final c = AngkaPoint(
          half + r.intn(areaWidth - size + 1),
          half + r.intn(areaHeight - size + 1),
        );
        var free = true;
        for (final q in pts) {
          final dx = c.x - q.x, dy = c.y - q.y;
          if (dx * dx + dy * dy < minDist) {
            free = false;
            break;
          }
        }
        if (free) {
          pts.add(c);
          placed = true;
          break;
        }
      }
      if (!placed) return null;
    }
    return pts;
  }

  static (int, List<AngkaPoint>) _jitterGrid(Mulberry32 r, int t, int size) {
    final cols = t <= 6 ? 3 : (t <= 12 ? 4 : 5);
    final rows = (t + cols - 1) ~/ cols;
    final cw = areaWidth ~/ cols, ch = areaHeight ~/ rows;
    var s = size;
    if (cw - gap < s) s = cw - gap;
    if (ch - gap < s) s = ch - gap;
    final slots = [for (var i = 0; i < cols * rows; i++) i];
    r.shuffle(slots);
    final pts = <AngkaPoint>[];
    for (var i = 0; i < t; i++) {
      final c = slots[i] % cols, row = slots[i] ~/ cols;
      final x = c * cw + gap ~/ 2 + s ~/ 2 + r.intn(cw - s - gap + 1);
      final y = row * ch + gap ~/ 2 + s ~/ 2 + r.intn(ch - s - gap + 1);
      pts.add(AngkaPoint(x, y));
    }
    return (s, pts);
  }
}

/// A picture centre in the 320 × 240 box.
class AngkaPoint extends Equatable {
  final int x;
  final int y;

  const AngkaPoint(this.x, this.y);

  @override
  List<Object?> get props => [x, y];
}

/// One generated question: [count] pictures of [objectId] at [points], plus
/// on mixed levels [distractorPoints] pictures of [distractorId] that are
/// not counted. [cells] are the empty ten-frame cells to draw.
class AngkaQuestion extends Equatable {
  final int count;
  final String objectId;
  final int size;
  final String layout;
  final List<AngkaPoint> points;
  final String distractorId;
  final List<AngkaPoint> distractorPoints;
  final List<AngkaPoint> cells;
  final bool review;

  const AngkaQuestion({
    required this.count,
    required this.objectId,
    required this.size,
    required this.layout,
    required this.points,
    this.distractorId = '',
    this.distractorPoints = const [],
    this.cells = const [],
    this.review = false,
  });

  @override
  List<Object?> get props => [
    count,
    objectId,
    size,
    layout,
    points,
    distractorId,
    distractorPoints,
    cells,
    review,
  ];
}
