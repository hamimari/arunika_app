/// Design D-PLAY, pure: states of one hunt being played.
enum PlayPhase { clue, confirm, move, treasure, confirmTreasure, done }

enum PlayEvent { ketemu, belum, benar, moveDone }

class PlayState {
  final PlayPhase phase;

  /// Position of the current clue (1..N).
  final int i;
  final int found;

  /// Device-local `yyyy-MM-dd` the play started.
  final String localDate;
  final String playId;

  const PlayState({
    required this.phase,
    required this.i,
    required this.found,
    required this.localDate,
    required this.playId,
  });

  factory PlayState.fromJson(Map<String, dynamic> j) => PlayState(
    phase: PlayPhase.values.byName(j['phase'] as String),
    i: j['i'] as int,
    found: j['found'] as int,
    localDate: j['local_date'] as String,
    playId: j['play_id'] as String,
  );

  Map<String, dynamic> toJson() => {
    'phase': phase.name,
    'i': i,
    'found': found,
    'local_date': localDate,
    'play_id': playId,
  };

  PlayState copyWith({PlayPhase? phase, int? i, int? found}) => PlayState(
    phase: phase ?? this.phase,
    i: i ?? this.i,
    found: found ?? this.found,
    localDate: localDate,
    playId: playId,
  );
}

class PlayMachine {
  /// `crossesDoor[k]` is whether clue k+1 is reached through a door.
  final List<bool> crossesDoor;
  final DateTime Function() clock;
  final String Function() newPlayId;

  PlayMachine({
    required this.crossesDoor,
    required this.newPlayId,
    this.clock = DateTime.now,
  });

  /// N: riddle clues plus the treasure.
  int get count => crossesDoor.length;

  String get today {
    final now = clock();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  PlayState start() => PlayState(
    phase: count <= 1 ? PlayPhase.treasure : PlayPhase.clue,
    i: 1,
    found: 0,
    localDate: today,
    playId: newPlayId(),
  );

  /// Resumes [saved] the same device-local day, else starts again.
  PlayState resume(PlayState? saved) {
    if (saved == null || saved.localDate != today || saved.i > count) {
      return start();
    }
    return switch (saved.phase) {
      PlayPhase.confirm => saved.copyWith(phase: PlayPhase.clue),
      PlayPhase.confirmTreasure => saved.copyWith(phase: PlayPhase.treasure),
      _ => saved,
    };
  }

  /// The next state; an event that does not apply leaves [s] unchanged.
  PlayState apply(PlayState s, PlayEvent event) {
    switch (s.phase) {
      case PlayPhase.clue:
        if (event == PlayEvent.ketemu && s.i < count) {
          return s.copyWith(phase: PlayPhase.confirm);
        }
      case PlayPhase.confirm:
        if (event == PlayEvent.belum) return s.copyWith(phase: PlayPhase.clue);
        if (event == PlayEvent.benar) {
          final next = s.i + 1;
          final phase = crossesDoor[next - 1]
              ? PlayPhase.move
              : (next < count ? PlayPhase.clue : PlayPhase.treasure);
          return s.copyWith(phase: phase, i: next, found: s.i);
        }
      case PlayPhase.move:
        if (event == PlayEvent.moveDone) {
          return s.copyWith(
            phase: s.i < count ? PlayPhase.clue : PlayPhase.treasure,
          );
        }
      case PlayPhase.treasure:
        if (event == PlayEvent.ketemu) {
          return s.copyWith(phase: PlayPhase.confirmTreasure);
        }
      case PlayPhase.confirmTreasure:
        if (event == PlayEvent.belum) {
          return s.copyWith(phase: PlayPhase.treasure);
        }
        if (event == PlayEvent.benar) {
          return s.copyWith(phase: PlayPhase.done, found: count);
        }
      case PlayPhase.done:
        break;
    }
    return s;
  }
}
