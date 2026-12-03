import 'dart:isolate';
import 'dart:typed_data';

import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:image/image.dart' as img;

/// What a prepared photo looks like: the JPEG to upload and the grey copy the
/// quality check reads.
class PreparedPhoto {
  final Uint8List jpeg;
  final PhotoQuality quality;
  final int width;
  final int height;

  const PreparedPhoto({
    required this.jpeg,
    required this.quality,
    required this.width,
    required this.height,
  });
}

/// The arguments the isolate gets. Plain data only: an isolate cannot be
/// handed a camera image or a plugin.
class _PrepareRequest {
  final Uint8List bytes;
  final int maxSide;
  final int quality;

  const _PrepareRequest(this.bytes, this.maxSide, this.quality);
}

/// Prepares a photo for upload, off the UI thread.
///
/// Decoding, resizing and re-encoding a camera photo takes long enough to drop
/// frames, and the camera preview is what a child is looking at, so all of it
/// runs in an isolate. What comes back is small: a JPEG of at most [maxSide]
/// on its long edge, which is all the providers need, and the two numbers the
/// quality check uses.
Future<PreparedPhoto> preparePhoto(
  Uint8List bytes, {
  int maxSide = 1024,
  int quality = 85,
}) => Isolate.run(() => _prepare(_PrepareRequest(bytes, maxSide, quality)));

PreparedPhoto _prepare(_PrepareRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) {
    // Not an image we can read; the caller refuses the capture.
    return PreparedPhoto(
      jpeg: Uint8List(0),
      quality: const PhotoQuality(sharpness: 0, brightness: 0),
      width: 0,
      height: 0,
    );
  }
  // Camera photos carry an orientation tag; bake it in so what the provider
  // sees is what the child saw.
  final upright = img.bakeOrientation(decoded);
  final longest = upright.width > upright.height
      ? upright.width
      : upright.height;
  final resized = longest > request.maxSide
      ? img.copyResize(
          upright,
          width: upright.width >= upright.height ? request.maxSide : null,
          height: upright.height > upright.width ? request.maxSide : null,
          interpolation: img.Interpolation.average,
        )
      : upright;

  final grey = Uint8List(resized.width * resized.height);
  var i = 0;
  for (var y = 0; y < resized.height; y++) {
    for (var x = 0; x < resized.width; x++) {
      final pixel = resized.getPixel(x, y);
      // Rec. 601 luma, the same weighting the quality thresholds were set on.
      grey[i++] = (0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b)
          .clamp(0, 255)
          .toInt();
    }
  }

  return PreparedPhoto(
    jpeg: Uint8List.fromList(img.encodeJpg(resized, quality: request.quality)),
    quality: measureQuality(grey, resized.width, resized.height),
    width: resized.width,
    height: resized.height,
  );
}
