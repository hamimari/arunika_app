import 'dart:io';
import 'dart:math';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

/// What the app can see in a photo by itself: faces and coarse labels.
///
/// It is wrapped in an interface because the tests cannot load ML Kit, and
/// because the face check is the one thing that must keep working even when
/// labelling fails — a photo with a face in it is never uploaded.
abstract class NatureVision {
  /// The largest face found, as a fraction of the photo's area, or 0 when
  /// there is none. A fraction rather than a count, because a passer-by in
  /// the background should not stop a child photographing a flower, while a
  /// photo *of* a face must never be uploaded.
  Future<double> largestFaceArea(String path, {int? width, int? height});

  Future<Map<String, double>> labels(String path);

  Future<void> dispose();
}

/// ML Kit on the device. Both models are bundled, so this works offline and
/// nothing is sent anywhere to run it.
class MlKitNatureVision implements NatureVision {
  FaceDetector? _faces;
  ImageLabeler? _labeler;

  FaceDetector get _faceDetector =>
      _faces ??= FaceDetector(options: FaceDetectorOptions());

  ImageLabeler get _imageLabeler => _labeler ??= ImageLabeler(
    options: ImageLabelerOptions(confidenceThreshold: 0.4),
  );

  @override
  Future<double> largestFaceArea(String path, {int? width, int? height}) async {
    final input = InputImage.fromFile(File(path));
    final found = await _faceDetector.processImage(input);
    if (found.isEmpty) return 0;
    var biggest = 0.0;
    for (final face in found) {
      final box = face.boundingBox;
      biggest = max(biggest, box.width.abs() * box.height.abs());
    }
    if (width == null || height == null || width <= 0 || height <= 0) {
      // Without the photo's size there is nothing to compare against, so the
      // safe reading is "this is a face photo".
      return 1;
    }
    return (biggest / (width * height)).clamp(0.0, 1.0);
  }

  @override
  Future<Map<String, double>> labels(String path) async {
    final input = InputImage.fromFile(File(path));
    final found = await _imageLabeler.processImage(input);
    return {
      for (final label in found) label.label.toLowerCase(): label.confidence,
    };
  }

  @override
  Future<void> dispose() async {
    await _faces?.close();
    await _labeler?.close();
    _faces = null;
    _labeler = null;
  }
}
