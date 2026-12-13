import 'package:arunika_app/core/tracing/letter_trace_session.dart';
import 'package:arunika_app/core/tracing/stroke_evaluator.dart';
import 'package:arunika_app/core/tracing/svg_path.dart';
import 'package:flutter_test/flutter_test.dart';

/// The top bar of a 7, drawn left to right, off-centre so its mirror is a
/// different place on the grid.
final bar = GuideStroke(
  order: 1,
  label: 'garis atas',
  path: parseTracePath('M40 60 L180 60'),
);

/// Drags from [from] to [to] in small steps.
StrokeResult drag(TracingThresholds t, Offset from, Offset to) {
  final a = StrokeAttempt(bar.samples, t);
  expect(a.begin(from), isTrue, reason: 'starts near an end');
  for (var i = 1; i <= 40; i++) {
    a.move(Offset.lerp(from, to, i / 40)!);
  }
  return a.end();
}

void main() {
  const forward = (Offset(40, 60), Offset(180, 60));
  const backward = (Offset(180, 60), Offset(40, 60));
  // The same bar mirrored left to right on the 300 grid: x → 300 − x.
  const mirrored = (Offset(260, 60), Offset(120, 60));

  test('Huruf rules: backwards fails as wrong direction', () {
    final r = drag(const TracingThresholds(), backward.$1, backward.$2);
    expect(r.passed, isFalse);
    expect(r.failure, StrokeFailure.wrongDirection);
  });

  test('direction not enforced: backwards passes, flagged reversed', () {
    final t = TracingThresholds.forTolerance('loose', enforceDirection: false);
    final r = drag(t, backward.$1, backward.$2);
    expect(r.passed, isTrue);
    expect(r.reversed, isTrue);
    expect(drag(t, forward.$1, forward.$2).reversed, isFalse);
  });

  test('mirror accepted: the mirrored bar passes, flagged mirrored', () {
    final off = TracingThresholds.forTolerance('loose');
    final a = StrokeAttempt(bar.samples, off);
    expect(a.begin(mirrored.$1), isFalse, reason: 'not near the guide');

    final on = TracingThresholds.forTolerance(
      'loose',
      acceptMirror: true,
      enforceDirection: false,
    );
    final r = drag(on, mirrored.$1, mirrored.$2);
    expect(r.passed, isTrue);
    expect(r.mirrored, isTrue);
  });

  test('tolerances widen and narrow the band', () {
    final loose = TracingThresholds.forTolerance('loose');
    final medium = TracingThresholds.forTolerance('medium');
    final strict = TracingThresholds.forTolerance('strict');
    expect(loose.radius, greaterThan(medium.radius));
    expect(strict.radius, lessThan(medium.radius));
    expect(medium.radius, const TracingThresholds().radius);
    // 26 units off the line: inside Longgar's band, outside Sedang's.
    expect(
      drag(loose, const Offset(40, 86), const Offset(180, 86)).passed,
      isTrue,
    );
    expect(
      drag(medium, const Offset(40, 86), const Offset(180, 86)).passed,
      isFalse,
    );
  });

  test('a two-digit trace (10) is 1 then 0', () {
    final s = LetterTraceSession(
      upper: [
        GuideStroke(
          order: 1,
          label: '1',
          path: parseTracePath('M150 40 L150 260'),
        ),
      ],
      lower: [bar],
      lowerRequired: true,
      thresholds: TracingThresholds.forTolerance('loose'),
    );
    expect(s.down(const Offset(150, 40)), isTrue);
    for (var y = 44.0; y <= 260; y += 4) {
      s.move(Offset(150, y));
    }
    expect(s.up(), TraceEvent.caseDone);
    expect(s.currentCase, LetterCase.lower);
    expect(s.down(const Offset(40, 60)), isTrue);
    for (var x = 44.0; x <= 180; x += 4) {
      s.move(Offset(x, 60));
    }
    expect(s.up(), TraceEvent.letterDone);
  });

  group('10 side by side', () {
    Matcher at(double x, double y) =>
        within<Offset>(distance: 0.001, from: Offset(x, y));
    GuideStroke line(String d) =>
        GuideStroke(order: 1, label: 'garis', path: parseTracePath(d));
    // A 1 drawn down the middle of its own grid, a 0 stand-in 120 wide.
    LetterTraceSession ten({String zero = 'M90 60 L210 60'}) =>
        LetterTraceSession.sideBySide(
          first: [line('M150 60 L150 240')],
          second: [line(zero)],
          thresholds: TracingThresholds.forTolerance(
            'loose',
            acceptMirror: true,
            enforceDirection: false,
          ),
        );
    TraceEvent trace(LetterTraceSession s, Offset from, Offset to) {
      expect(s.down(from), isTrue);
      for (var i = 1; i <= 40; i++) {
        s.move(Offset.lerp(from, to, i / 40)!);
      }
      return s.up();
    }

    test('the 1 stands left of the 0, centred, at their own height', () {
      final s = ten();
      expect(s.gridWidth, 300);
      final one = s.currentStrokes.single.samples;
      expect(one.first, at(55, 60));
      expect(one.last, at(55, 240));
      final zero = s.waitingStrokes.single.samples;
      expect(zero.first, at(125, 60));
      expect(zero.last, at(245, 60));
      expect(s.finishedStrokes, isEmpty);
    });

    test('wide digits widen the grid instead of shrinking', () {
      final s = LetterTraceSession.sideBySide(
        first: [line('M40 60 L240 60')],
        second: [line('M50 60 L250 60')],
        thresholds: const TracingThresholds(),
      );
      // 200 + 70 between + 200, and 30 either side.
      expect(s.gridWidth, 530);
      expect(s.currentStrokes.single.samples.first.dx, 30);
      expect(s.waitingStrokes.single.samples.last.dx, 500);
    });

    test('the finished 1 stays while the 0 is traced', () {
      final s = ten();
      expect(
        trace(s, const Offset(55, 60), const Offset(55, 240)),
        TraceEvent.caseDone,
      );
      expect(s.finishedStrokes.single.samples.first, at(55, 60));
      expect(s.waitingStrokes, isEmpty);
      expect(
        trace(s, const Offset(125, 60), const Offset(245, 60)),
        TraceEvent.letterDone,
      );

      s.restart();
      expect(s.finishedStrokes, isEmpty);
      expect(s.waitingStrokes, hasLength(1));
    });

    test('a mirrored digit is judged within its own place', () {
      // Left of centre in its own grid, so its mirror is to the right.
      final s = ten(zero: 'M60 60 L180 60');
      trace(s, const Offset(55, 60), const Offset(55, 240));
      final at = s.currentStrokes.single.samples.first.dx - 60;
      // x → 300 − x on the digit's own grid, then moved with the digit.
      expect(
        trace(s, Offset(at + 240, 60), Offset(at + 120, 60)),
        TraceEvent.letterDone,
      );
      expect(s.lastResult!.mirrored, isTrue);
    });

    test('a single character has nothing beside it', () {
      final s = LetterTraceSession(upper: [bar], lower: [bar]);
      expect(s.gridWidth, 300);
      expect(s.waitingStrokes, isEmpty);
      expect(s.finishedStrokes, isEmpty);
    });
  });
}
