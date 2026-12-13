import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:arunika_app/core/tracing/guide_sampler.dart';
import 'package:arunika_app/core/tracing/stroke_evaluator.dart';
import 'package:arunika_app/core/tracing/svg_path.dart';

/// A guide stroke ready to trace.
class GuideStroke {
  final int order;
  final String label;
  final TracePath path;
  final List<Offset> samples;

  /// The middle of the 300 grid this stroke was drawn on.
  final double mirrorX;

  GuideStroke({required this.order, required this.label, required this.path})
    : samples = sampleGuide(path),
      mirrorX = kTraceGrid / 2;

  GuideStroke._moved(GuideStroke s, double dx)
    : order = s.order,
      label = s.label,
      path = s.path,
      samples = [for (final p in s.samples) p.translate(dx, 0)],
      mirrorX = s.mirrorX + dx;

  Offset get start => samples.first;
}

enum LetterCase { upper, lower }

/// What happened when the finger lifted.
enum TraceEvent {
  /// The touch didn't start near the active stroke; nothing was counted.
  ignored,

  /// The stroke passed and the next one is active.
  strokePassed,

  /// The stroke passed and the upper case is done; the lower case begins.
  caseDone,

  /// Every required stroke passed.
  letterDone,

  /// The stroke failed and was reset.
  strokeFailed,

  /// The stroke failed `maxFailures` times in a row: show the retry pop-up.
  needsHelp,
}

/// Tracing one letter: strokes in order, upper case then (when required)
/// lower case.
class LetterTraceSession {
  final Map<LetterCase, List<GuideStroke>> strokes;
  final bool lowerRequired;
  final TracingThresholds thresholds;

  /// Both cases share the canvas, the first on the left (the digits of 10).
  /// Letters are shown one at a time.
  final bool showsBoth;

  /// Width of the drawing area; its height is always the 300 grid.
  final double gridWidth;

  LetterCase _case = LetterCase.upper;
  int _active = 0;
  int _failures = 0;
  StrokeAttempt? _attempt;
  StrokeResult? _lastResult;
  final List<StrokeResult> _passed = [];

  LetterTraceSession({
    required List<GuideStroke> upper,
    List<GuideStroke> lower = const [],
    this.lowerRequired = false,
    this.thresholds = const TracingThresholds(),
    this.showsBoth = false,
    this.gridWidth = kTraceGrid,
  }) : strokes = {
         LetterCase.upper: [...upper]
           ..sort((a, b) => a.order.compareTo(b.order)),
         LetterCase.lower: [...lower]
           ..sort((a, b) => a.order.compareTo(b.order)),
       };

  // Room between two characters, and between them and the edges.
  static const _between = 70.0;
  static const _edge = 30.0;

  /// [first] and [second] next to each other, traced in that order. Each
  /// keeps its size and height; only very wide pairs widen the drawing area.
  factory LetterTraceSession.sideBySide({
    required List<GuideStroke> first,
    required List<GuideStroke> second,
    required TracingThresholds thresholds,
  }) {
    (double, double) span(List<GuideStroke> strokes) {
      final xs = [
        for (final s in strokes)
          for (final p in s.samples) p.dx,
      ];
      return (xs.reduce(math.min), xs.reduce(math.max));
    }

    final (left1, right1) = span(first);
    final (left2, right2) = span(second);
    final pair = (right1 - left1) + _between + (right2 - left2);
    final width = math.max(kTraceGrid, pair + 2 * _edge);
    final start = (width - pair) / 2;
    final dx1 = start - left1;
    final dx2 = start + (right1 - left1) + _between - left2;
    return LetterTraceSession(
      upper: [for (final s in first) GuideStroke._moved(s, dx1)],
      lower: [for (final s in second) GuideStroke._moved(s, dx2)],
      lowerRequired: true,
      thresholds: thresholds,
      showsBoth: true,
      gridWidth: width,
    );
  }

  /// Already traced and still on the canvas.
  List<GuideStroke> get finishedStrokes =>
      showsBoth && _case == LetterCase.lower
      ? strokes[LetterCase.upper]!
      : const [];

  /// On the canvas, waiting for their turn.
  List<GuideStroke> get waitingStrokes => showsBoth && _case == LetterCase.upper
      ? strokes[LetterCase.lower]!
      : const [];

  LetterCase get currentCase => _case;
  List<GuideStroke> get currentStrokes => strokes[_case]!;

  /// Index of the stroke to trace next in [currentStrokes].
  int get activeIndex => _active;
  GuideStroke? get activeStroke =>
      _active < currentStrokes.length ? currentStrokes[_active] : null;

  /// The attempt in progress, for painting its coverage.
  StrokeAttempt? get attempt => _attempt;

  /// Why the last attempt failed, if it did.
  StrokeFailure? get lastFailure => _lastResult?.failure;

  /// The last judged attempt (e.g. passed but [StrokeResult.reversed]).
  StrokeResult? get lastResult => _lastResult;

  /// Letter score: mean of coverage × accuracy over every passed stroke.
  double get score {
    if (_passed.isEmpty) return 0;
    final sum = _passed.fold<double>(0, (s, r) => s + r.score);
    return double.parse((sum / _passed.length).toStringAsFixed(2));
  }

  bool _letterComplete = false;
  bool get letterComplete => _letterComplete;

  /// Finger down. Returns false when the touch is ignored.
  bool down(Offset p) {
    final stroke = activeStroke;
    if (stroke == null || _letterComplete) return false;
    final a = StrokeAttempt(
      stroke.samples,
      thresholds,
      mirrorX: stroke.mirrorX,
    );
    if (!a.begin(p)) {
      _attempt = null;
      return false;
    }
    _attempt = a;
    return true;
  }

  /// Finger moves; returns whether newly covered samples need repainting.
  bool move(Offset p) => _attempt?.move(p) ?? false;

  /// Finger up: judge the attempt.
  TraceEvent up() {
    final a = _attempt;
    if (a == null) return TraceEvent.ignored;
    final r = a.end();
    _lastResult = r;
    _attempt = null;
    if (!r.passed) {
      _failures++;
      if (_failures >= thresholds.maxFailures) {
        _failures = 0;
        return TraceEvent.needsHelp;
      }
      return TraceEvent.strokeFailed;
    }
    _failures = 0;
    _passed.add(r);
    _active++;
    if (_active < currentStrokes.length) return TraceEvent.strokePassed;
    if (_case == LetterCase.upper &&
        lowerRequired &&
        strokes[LetterCase.lower]!.isNotEmpty) {
      _case = LetterCase.lower;
      _active = 0;
      return TraceEvent.caseDone;
    }
    _letterComplete = true;
    return TraceEvent.letterDone;
  }

  /// "Ulangi": clears every stroke of the current case.
  void resetCase() {
    final cleared = currentStrokes.length;
    final keep = _passed.length - (_active.clamp(0, cleared));
    _passed.removeRange(keep.clamp(0, _passed.length), _passed.length);
    _active = 0;
    _failures = 0;
    _attempt = null;
    _lastResult = null;
    _letterComplete = false;
  }

  /// "Tebalkan lagi": start the whole letter over.
  void restart() {
    _case = LetterCase.upper;
    _passed.clear();
    resetCase();
  }
}
