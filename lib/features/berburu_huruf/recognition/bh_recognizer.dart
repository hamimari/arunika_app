import 'dart:typed_data';

import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:equatable/equatable.dart';

/// One label the on-device model saw.
class BhLabel extends Equatable {
  final String text;
  final double confidence;

  const BhLabel(this.text, this.confidence);

  @override
  List<Object?> get props => [text, confidence];
}

/// On-device recognition and the photo clean-up before anything is uploaded.
/// An interface so the check flow can be tested without a camera or ML Kit.
abstract class BhRecognizer {
  Future<List<BhLabel>> label(String path);

  /// A small JPEG (≤512 px) with every face blurred, or null when that can't
  /// be guaranteed, in which case nothing may be uploaded.
  Future<Uint8List?> prepareUpload(String path);
}

class BhMatch {
  /// The accepted word, or null when the device isn't sure.
  final BhWord? word;
  final double confidence;

  /// Bank words the labels hint at, best first: server candidates and picker.
  final List<BhWord> likely;

  /// Labels no bank word claims, counted for the content team.
  final List<String> unmatched;

  const BhMatch({
    this.word,
    this.confidence = 0,
    this.likely = const [],
    this.unmatched = const [],
  });
}

/// Maps model labels onto the closed word bank. A label is accepted only at
/// [BhPack.deviceThreshold] or above. When several words share the best
/// label, the one of the hunted [letter] wins. Unsafe words always win at the
/// threshold, so a knife is never passed off as something else.
BhMatch matchLabels(List<BhLabel> labels, BhPack pack, String letter) {
  final sorted = [...labels]
    ..sort((a, b) => b.confidence.compareTo(a.confidence));
  final likely = <BhWord>[];
  final unmatched = <String>[];
  BhWord? best;
  BhWord? unsafe;
  var confidence = 0.0;
  var unsafeConfidence = 0.0;
  for (final label in sorted) {
    final key = label.text.trim().toLowerCase();
    final words =
        pack.words
            .where((w) => w.modelLabels.any((l) => l.toLowerCase() == key))
            .toList()
          ..sort(
            (a, b) =>
                (a.letter == letter ? 0 : 1) - (b.letter == letter ? 0 : 1),
          );
    if (words.isEmpty) {
      if (label.confidence >= 0.6 && unmatched.length < 3) unmatched.add(key);
      continue;
    }
    for (final w in words) {
      if (!w.unsafe && !likely.contains(w)) likely.add(w);
    }
    if (label.confidence < pack.deviceThreshold) continue;
    for (final w in words) {
      if (w.unsafe && unsafe == null) {
        unsafe = w;
        unsafeConfidence = label.confidence;
      }
    }
    if (best == null && !words.first.unsafe) {
      best = words.first;
      confidence = label.confidence;
    }
  }
  return BhMatch(
    word: unsafe ?? best,
    confidence: unsafe != null ? unsafeConfidence : confidence,
    likely: likely,
    unmatched: unmatched,
  );
}

/// Up to [max] candidate words: the likely ones first, then the hunted
/// letter's, so the server and the picker always have something to choose.
List<BhWord> candidatesFor(
  BhMatch match,
  BhPack pack,
  String letter, {
  int max = 20,
}) {
  final out = <BhWord>[...match.likely];
  for (final w in pack.forLetter(letter)) {
    if (!out.contains(w)) out.add(w);
  }
  return out.take(max).toList();
}
