import 'dart:math';
import 'dart:typed_data';

/// Why a photo was not sent. The names are what the backend counts, so the
/// thresholds can be tuned from the backoffice reports.
class RefusalReason {
  static const String face = 'face';
  static const String blur = 'blur';
  static const String dark = 'dark';
  static const String notNature = 'not_nature';
}

/// What the on-device pass decided about one photo.
class PhotoCheckResult {
  /// Null when the photo may be sent; otherwise one of [RefusalReason].
  final String? refusal;

  /// The group the on-device labeller thinks it sees (flower, insect, ...),
  /// used to pick a provider. Empty when it is not sure.
  final String groupHint;

  /// The labels worth sending. They raise the safety floor on the backend —
  /// a "spider" label makes the answer no-touch even if the species is not in
  /// the library — so they are sent even when the group hint is empty.
  final List<String> hintLabels;

  const PhotoCheckResult({
    this.refusal,
    this.groupHint = '',
    this.hintLabels = const [],
  });

  bool get allowed => refusal == null;
}

/// How sharp and how bright a photo is, measured on its grey values.
class PhotoQuality {
  /// Variance of the Laplacian: low means out of focus.
  final double sharpness;

  /// Mean brightness, 0–255.
  final double brightness;

  const PhotoQuality({required this.sharpness, required this.brightness});
}

/// The thresholds the capture flow uses.
///
/// The backend sends its own in the config, so they can be tuned from the
/// backoffice after an evaluation; these are the values the app was tested
/// with and what it falls back to.
class PhotoCheckThresholds {
  /// Below this Laplacian variance the picture is too soft to identify.
  final double minSharpness;

  /// Below this mean brightness there is not enough light.
  final double minBrightness;

  /// A label is only trusted above this confidence.
  final double minLabelConfidence;

  /// A face covering at least this fraction of the photo stops the upload.
  /// Small faces in the background are tolerated; a photo *of* a child is not.
  final double maxFaceArea;

  const PhotoCheckThresholds({
    this.minSharpness = 100,
    this.minBrightness = 40,
    this.minLabelConfidence = 0.5,
    this.maxFaceArea = 0.04,
  });

  static const PhotoCheckThresholds defaults = PhotoCheckThresholds();
}

/// Labels that mean "this is a living thing outdoors", grouped the way the
/// backend routes them. Anything not here is not nature as far as the app is
/// concerned, and the photo is refused before it leaves the device.
const Map<String, List<String>> natureLabelGroups = {
  'flower': ['flower', 'petal', 'blossom', 'rose', 'bunga'],
  'tree': ['tree', 'leaf', 'branch', 'trunk', 'forest'],
  'plant': ['plant', 'grass', 'herb', 'moss', 'fern', 'shrub', 'vegetable'],
  'insect': [
    'insect',
    'butterfly',
    'bee',
    'beetle',
    'ant',
    'dragonfly',
    'moth',
    'caterpillar',
    'grasshopper',
  ],
  'bird': ['bird', 'feather', 'beak', 'wing'],
  'mammal': ['mammal', 'cat', 'dog', 'rabbit', 'squirrel', 'cow', 'goat'],
  'reptile': ['reptile', 'lizard', 'snake', 'turtle', 'gecko'],
  'amphibian': ['amphibian', 'frog', 'toad'],
  'fish': ['fish', 'aquarium'],
  'spider': ['spider', 'web', 'arachnid'],
  'mushroom': ['mushroom', 'fungus', 'toadstool'],
};

/// Labels that must reach the backend whatever else the photo shows, because
/// they can only raise the safety floor: something that might be a spider is
/// answered as no-touch even when nothing in the library matches.
const Set<String> neverSafeHintLabels = {
  'spider',
  'arachnid',
  'snake',
  'lizard',
  'reptile',
  'mushroom',
  'fungus',
  'toadstool',
  'scorpion',
  'centipede',
  'wasp',
  'hornet',
};

/// Picks the route group from on-device labels.
///
/// Confidence is not what decides: a never-safe label wins over a more
/// confident ordinary one, because being wrong in that direction costs a child
/// a touch of something dangerous.
String groupForLabels(
  Map<String, double> labels, {
  PhotoCheckThresholds thresholds = PhotoCheckThresholds.defaults,
}) {
  String best = '';
  double bestScore = 0;
  for (final entry in labels.entries) {
    final label = entry.key.toLowerCase();
    if (entry.value < thresholds.minLabelConfidence) continue;
    for (final group in natureLabelGroups.entries) {
      if (!group.value.any((word) => label.contains(word))) continue;
      final dangerous = neverSafeHintLabels.any((w) => label.contains(w));
      final score = dangerous ? entry.value + 1 : entry.value;
      if (score > bestScore) {
        bestScore = score;
        best = group.key;
      }
    }
  }
  return best;
}

/// The labels worth sending with the photo: the ones that name a group, plus
/// every never-safe label, even below the confidence threshold.
List<String> hintLabelsFor(
  Map<String, double> labels, {
  PhotoCheckThresholds thresholds = PhotoCheckThresholds.defaults,
}) {
  final out = <String>{};
  for (final entry in labels.entries) {
    final label = entry.key.toLowerCase();
    final dangerous = neverSafeHintLabels.any((w) => label.contains(w));
    if (dangerous) {
      out.add(label);
      continue;
    }
    if (entry.value < thresholds.minLabelConfidence) continue;
    final known = natureLabelGroups.values.any(
      (words) => words.any((word) => label.contains(word)),
    );
    if (known) out.add(label);
  }
  return out.toList()..sort();
}

/// Decides what to do with a photo, given what the detectors found.
///
/// The order is the order of harm: a face big enough to be the subject stops
/// everything, then quality, then whether there is anything natural in the
/// picture at all. The decision is kept away from the camera screen so it can
/// be tested on fixed inputs.
PhotoCheckResult decidePhoto({
  required double largestFaceArea,
  required PhotoQuality quality,
  required Map<String, double> labels,
  PhotoCheckThresholds thresholds = PhotoCheckThresholds.defaults,
}) {
  if (largestFaceArea >= thresholds.maxFaceArea) {
    return const PhotoCheckResult(refusal: RefusalReason.face);
  }
  if (quality.brightness < thresholds.minBrightness) {
    return const PhotoCheckResult(refusal: RefusalReason.dark);
  }
  if (quality.sharpness < thresholds.minSharpness) {
    return const PhotoCheckResult(refusal: RefusalReason.blur);
  }
  final group = groupForLabels(labels, thresholds: thresholds);
  final hints = hintLabelsFor(labels, thresholds: thresholds);
  if (group.isEmpty && hints.isEmpty) {
    return const PhotoCheckResult(refusal: RefusalReason.notNature);
  }
  return PhotoCheckResult(groupHint: group, hintLabels: hints);
}

/// Measures sharpness and brightness on a greyscale image.
///
/// This is the part that runs in an isolate: it walks every pixel, which is
/// long enough to drop frames on the camera screen if it ran on the UI thread.
PhotoQuality measureQuality(Uint8List grey, int width, int height) {
  if (width < 3 || height < 3 || grey.length < width * height) {
    return const PhotoQuality(sharpness: 0, brightness: 0);
  }
  var sum = 0.0;
  for (var i = 0; i < width * height; i++) {
    sum += grey[i];
  }
  final mean = sum / (width * height);

  // Laplacian variance: the usual cheap focus measure.
  var lapSum = 0.0;
  var lapSquares = 0.0;
  var count = 0;
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final i = y * width + x;
      final value =
          (4 * grey[i] -
                  grey[i - 1] -
                  grey[i + 1] -
                  grey[i - width] -
                  grey[i + width])
              .toDouble();
      lapSum += value;
      lapSquares += value * value;
      count++;
    }
  }
  if (count == 0) return PhotoQuality(sharpness: 0, brightness: mean);
  final lapMean = lapSum / count;
  final variance = max(0.0, lapSquares / count - lapMean * lapMean);
  return PhotoQuality(sharpness: variance, brightness: mean);
}
