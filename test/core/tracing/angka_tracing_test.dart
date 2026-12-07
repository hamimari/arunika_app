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
}
