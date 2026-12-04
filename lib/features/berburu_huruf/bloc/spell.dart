/// One step of "Eja berikutnya": which tiles light up while a syllable sounds.
class SpellStep {
  final int start;
  final int end;
  final String text;

  const SpellStep(this.start, this.end, this.text);
}

/// The syllable steps of [syllables] over the word's letters.
List<SpellStep> spellSteps(List<String> syllables) {
  final out = <SpellStep>[];
  var at = 0;
  for (final s in syllables) {
    out.add(SpellStep(at, at + s.length, s));
    at += s.length;
  }
  return out;
}

/// Level 3: the child taps shuffled tiles in the word's order.
class SusunPuzzle {
  final String target;
  final List<String> tiles;
  final Set<int> used;
  final int filled;

  SusunPuzzle._(this.target, this.tiles, this.used, this.filled);

  factory SusunPuzzle(String word, {List<String>? tiles}) {
    final target = word.replaceAll(' ', '').toLowerCase();
    var shuffled = tiles ?? (target.split('')..shuffle());
    // A puzzle that is already solved teaches nothing.
    if (tiles == null && shuffled.join() == target) {
      shuffled = shuffled.reversed.toList();
    }
    return SusunPuzzle._(target, shuffled, const {}, 0);
  }

  bool get done => filled == target.length;
  String get next => done ? '' : target[filled];

  /// The puzzle after tapping tile [i], or null when it is not the next
  /// letter.
  SusunPuzzle? tap(int i) {
    if (done || used.contains(i) || tiles[i] != next) return null;
    return SusunPuzzle._(target, tiles, {...used, i}, filled + 1);
  }

  SusunPuzzle reset() => SusunPuzzle._(target, tiles, const {}, 0);
}
