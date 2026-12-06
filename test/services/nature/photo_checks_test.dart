import 'dart:typed_data';

import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// A flat grey image: no edges at all, so the sharpness measure is near zero.
Uint8List flat(int width, int height, int value) =>
    Uint8List.fromList(List.filled(width * height, value));

/// A chequerboard: the sharpest thing of its size, used as "in focus".
Uint8List checks(int width, int height) {
  final out = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      out[y * width + x] = (x + y) % 2 == 0 ? 20 : 235;
    }
  }
  return out;
}

void main() {
  group('decidePhoto', () {
    const sharp = PhotoQuality(sharpness: 900, brightness: 140);

    test('a face big enough to be the subject stops the photo first', () {
      final result = decidePhoto(
        largestFaceArea: 0.2,
        quality: sharp,
        labels: const {'flower': 0.99},
      );
      expect(result.allowed, isFalse);
      expect(result.refusal, RefusalReason.face);
    });

    test('a small face in the background does not stop it', () {
      final result = decidePhoto(
        largestFaceArea: 0.01,
        quality: sharp,
        labels: const {'flower': 0.99},
      );
      expect(result.allowed, isTrue);
    });

    test('a dark photo is refused before the blur check', () {
      final result = decidePhoto(
        largestFaceArea: 0,
        quality: const PhotoQuality(sharpness: 5, brightness: 10),
        labels: const {'flower': 0.99},
      );
      expect(result.refusal, RefusalReason.dark);
    });

    test('a blurry photo is refused', () {
      final result = decidePhoto(
        largestFaceArea: 0,
        quality: const PhotoQuality(sharpness: 10, brightness: 140),
        labels: const {'flower': 0.99},
      );
      expect(result.refusal, RefusalReason.blur);
    });

    test('a photo with nothing natural in it is refused', () {
      final result = decidePhoto(
        largestFaceArea: 0,
        quality: sharp,
        labels: const {'television': 0.95, 'furniture': 0.9},
      );
      expect(result.refusal, RefusalReason.notNature);
    });

    test('a good photo passes with its group and hints', () {
      final result = decidePhoto(
        largestFaceArea: 0,
        quality: sharp,
        labels: const {'flower': 0.92, 'petal': 0.81, 'table': 0.7},
      );
      expect(result.allowed, isTrue);
      expect(result.groupHint, 'flower');
      expect(result.hintLabels, containsAll(<String>['flower', 'petal']));
      expect(result.hintLabels, isNot(contains('table')));
    });
  });

  group('labels', () {
    test('a never-safe label wins over a more confident ordinary one', () {
      // The labeller is surer it is a flower, but a spider in the frame is
      // what a child must not touch, so that is what the backend is told.
      final group = groupForLabels(const {'flower': 0.95, 'spider': 0.62});
      expect(group, 'spider');
    });

    test('the thresholds the backend sends are the ones used', () {
      // The same labels, judged with a stricter confidence from the config.
      const strict = PhotoCheckThresholds(minLabelConfidence: 0.95);
      expect(groupForLabels(const {'flower': 0.9}), 'flower');
      expect(groupForLabels(const {'flower': 0.9}, thresholds: strict), '');
    });

    test('a never-safe label is sent even below the confidence threshold', () {
      final hints = hintLabelsFor(const {'snake': 0.2, 'leaf': 0.9});
      expect(hints, contains('snake'));
      expect(hints, contains('leaf'));
    });

    test('an unknown label is not sent at all', () {
      expect(hintLabelsFor(const {'keyboard': 0.99}), isEmpty);
      expect(groupForLabels(const {'keyboard': 0.99}), '');
    });
  });

  group('measureQuality', () {
    test('a flat image is not sharp, and its brightness is its value', () {
      final q = measureQuality(flat(32, 32, 128), 32, 32);
      expect(q.sharpness, lessThan(PhotoCheckThresholds.defaults.minSharpness));
      expect(q.brightness, closeTo(128, 0.01));
    });

    test('a detailed image is sharp', () {
      final q = measureQuality(checks(32, 32), 32, 32);
      expect(
        q.sharpness,
        greaterThan(PhotoCheckThresholds.defaults.minSharpness),
      );
    });

    test('a dark image is below the brightness threshold', () {
      final q = measureQuality(flat(32, 32, 12), 32, 32);
      expect(
        q.brightness,
        lessThan(PhotoCheckThresholds.defaults.minBrightness),
      );
    });

    test('a too-small buffer is treated as unusable rather than crashing', () {
      final q = measureQuality(Uint8List(4), 32, 32);
      expect(q.sharpness, 0);
      expect(q.brightness, 0);
    });
  });
}
