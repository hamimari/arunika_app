import 'dart:typed_data';
import 'dart:math';

import 'package:image/image.dart' as img;

/// A face box in source image pixels.
typedef FaceBox = ({int left, int top, int width, int height});

/// Longest side and size limits of an uploaded photo (the server's limits are
/// 1024 px and 300 KB).
const bhUploadMaxSide = 512;
const bhUploadMaxBytes = 300 * 1024;

/// Pixelates and blurs every face box, shrinks to [bhUploadMaxSide] and
/// re-encodes, which also drops EXIF. Null when [bytes] can't be decoded or
/// the result is still too big.
Uint8List? sanitizePhoto(Uint8List bytes, List<FaceBox> faces) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  var photo = img.bakeOrientation(decoded);
  for (final f in faces) {
    // A margin covers hair and chin around the detector's box.
    final mx = (f.width * 0.2).round(), my = (f.height * 0.2).round();
    final x = max(0, f.left - mx), y = max(0, f.top - my);
    final w = min(photo.width - x, f.width + 2 * mx);
    final h = min(photo.height - y, f.height + 2 * my);
    if (w <= 0 || h <= 0) continue;
    final face = img.copyCrop(photo, x: x, y: y, width: w, height: h);
    final tiny = img.copyResize(face, width: 6);
    final blurred = img.copyResize(
      tiny,
      width: w,
      height: h,
      interpolation: img.Interpolation.linear,
    );
    img.compositeImage(photo, blurred, dstX: x, dstY: y);
  }
  if (max(photo.width, photo.height) > bhUploadMaxSide) {
    photo = photo.width >= photo.height
        ? img.copyResize(photo, width: bhUploadMaxSide)
        : img.copyResize(photo, height: bhUploadMaxSide);
  }
  photo.exif = img.ExifData();
  final out = img.encodeJpg(photo, quality: 80);
  return out.length > bhUploadMaxBytes ? null : out;
}
