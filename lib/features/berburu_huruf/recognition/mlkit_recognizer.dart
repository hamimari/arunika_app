import 'dart:io';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/photo_privacy.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// ML Kit's bundled models: free and offline.
class MlKitRecognizer implements BhRecognizer {
  @override
  Future<List<BhLabel>> label(String path) async {
    final labeler = ImageLabeler(
      options: ImageLabelerOptions(confidenceThreshold: 0.5),
    );
    try {
      final labels = await labeler.processImage(InputImage.fromFilePath(path));
      return [for (final l in labels) BhLabel(l.label, l.confidence)];
    } catch (e) {
      AppLogger.warning('Labelling failed', name: 'Berburu', error: e);
      return const [];
    } finally {
      await labeler.close();
    }
  }

  @override
  Future<Uint8List?> prepareUpload(String path) async {
    final detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.05,
      ),
    );
    File? upright;
    try {
      // Detect on an upright copy so the boxes line up with the pixels.
      final decoded = img.decodeImage(await File(path).readAsBytes());
      if (decoded == null) return null;
      final bytes = img.encodeJpg(img.bakeOrientation(decoded), quality: 92);
      upright = File('${(await getTemporaryDirectory()).path}/bh_upright.jpg');
      await upright.writeAsBytes(bytes, flush: true);
      final faces = await detector.processImage(
        InputImage.fromFilePath(upright.path),
      );
      return compute(_sanitize, (
        bytes,
        <FaceBox>[
          for (final f in faces)
            (
              left: f.boundingBox.left.round(),
              top: f.boundingBox.top.round(),
              width: f.boundingBox.width.round(),
              height: f.boundingBox.height.round(),
            ),
        ],
      ));
    } catch (e) {
      // Fail closed: no face check, no upload.
      AppLogger.warning('Photo not prepared', name: 'Berburu', error: e);
      return null;
    } finally {
      await detector.close();
      if (upright != null && await upright.exists()) await upright.delete();
    }
  }
}

Uint8List? _sanitize((Uint8List, List<FaceBox>) args) =>
    sanitizePhoto(args.$1, args.$2);
