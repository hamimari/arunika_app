import 'package:arunika_app/features/peta_petualangan/domain/play_machine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var now = DateTime(2026, 12, 8, 10);
  var ids = 0;
  PlayMachine machine(List<bool> doors) => PlayMachine(
    crossesDoor: doors,
    newPlayId: () => 'play${++ids}',
    clock: () => now,
  );

  setUp(() {
    now = DateTime(2026, 12, 8, 10);
    ids = 0;
  });

  group('play_machine_test', () {
    test('runs a whole hunt through every transition', () {
      final m = machine([false, false, true, false]);
      var s = m.start();
      expect((s.phase, s.i, s.found), (PlayPhase.clue, 1, 0));
      s = m.apply(s, PlayEvent.ketemu);
      expect(s.phase, PlayPhase.confirm);
      s = m.apply(s, PlayEvent.benar);
      expect((s.phase, s.i, s.found), (PlayPhase.clue, 2, 1));
      s = m.apply(m.apply(s, PlayEvent.ketemu), PlayEvent.benar);
      expect((s.phase, s.i, s.found), (PlayPhase.move, 3, 2));
      s = m.apply(s, PlayEvent.moveDone);
      expect(s.phase, PlayPhase.clue);
      s = m.apply(m.apply(s, PlayEvent.ketemu), PlayEvent.benar);
      expect((s.phase, s.i, s.found), (PlayPhase.treasure, 4, 3));
      s = m.apply(s, PlayEvent.ketemu);
      expect(s.phase, PlayPhase.confirmTreasure);
      s = m.apply(s, PlayEvent.belum);
      expect(s.phase, PlayPhase.treasure);
      s = m.apply(m.apply(s, PlayEvent.ketemu), PlayEvent.benar);
      expect((s.phase, s.found), (PlayPhase.done, 4));
      // done is terminal.
      for (final e in PlayEvent.values) {
        expect(m.apply(s, e), same(s));
      }
    });

    test('Belum returns to clue', () {
      final m = machine([false, false, false]);
      final s = m.apply(m.apply(m.start(), PlayEvent.ketemu), PlayEvent.belum);
      expect((s.phase, s.i, s.found), (PlayPhase.clue, 1, 0));
    });

    test('move entered only on crosses_door', () {
      for (final crosses in [true, false]) {
        final m = machine([false, crosses, false]);
        final s = m.apply(
          m.apply(m.start(), PlayEvent.ketemu),
          PlayEvent.benar,
        );
        expect(s.phase, crosses ? PlayPhase.move : PlayPhase.clue);
      }
    });

    test('a door before the treasure ends in the treasure', () {
      final m = machine([false, false, true]);
      var s = m.apply(m.apply(m.start(), PlayEvent.ketemu), PlayEvent.benar);
      s = m.apply(m.apply(s, PlayEvent.ketemu), PlayEvent.benar);
      expect(s.phase, PlayPhase.move);
      expect(m.apply(s, PlayEvent.moveDone).phase, PlayPhase.treasure);
    });

    test('events that do not apply change nothing', () {
      final m = machine([false, false, false]);
      final s = m.start();
      expect(m.apply(s, PlayEvent.benar), same(s));
      expect(m.apply(s, PlayEvent.moveDone), same(s));
    });

    test('resumes the same day and restarts the next', () {
      final m = machine([false, false, true]);
      final started = m.start();
      final confirming = m.apply(started, PlayEvent.ketemu);
      expect(m.resume(confirming).phase, PlayPhase.clue);
      expect(m.resume(confirming).playId, started.playId);
      final moving = confirming.copyWith(phase: PlayPhase.move, i: 3);
      expect(m.resume(moving).phase, PlayPhase.move);
      expect(
        m.resume(moving.copyWith(phase: PlayPhase.confirmTreasure)).phase,
        PlayPhase.treasure,
      );
      now = DateTime(2026, 12, 9, 0, 1);
      final next = m.resume(confirming);
      expect((next.phase, next.i, next.found), (PlayPhase.clue, 1, 0));
      expect(next.playId, isNot(started.playId));
    });

    test('a saved state survives a round trip', () {
      final s = machine([false, false, false]).start();
      expect(PlayState.fromJson(s.toJson()).toJson(), s.toJson());
    });
  });
}
