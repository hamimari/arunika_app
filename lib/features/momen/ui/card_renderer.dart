import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:arunika_app/core/utils/uuid.dart';
import 'package:arunika_app/features/momen/ui/share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Draws a [ShareCard] off-screen at exactly the shape's pixel size and
/// encodes it as a JPEG q90 without metadata (design D10).
class CardRenderer {
  const CardRenderer();

  Future<Uint8List> renderJpeg(BuildContext context, Widget card, CardShape shape) async {
    final key = GlobalKey();
    final overlay = Overlay.of(context, rootOverlay: true);
    final size = shape.logical;
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -size.width - 100,
        top: 0,
        width: size.width,
        height: size.height,
        child: Material(
          type: MaterialType.transparency,
          child: RepaintBoundary(key: key, child: card),
        ),
      ),
    );
    overlay.insert(entry);
    try {
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: shape.pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return await _toJpeg(data!.buffer.asUint8List());
    } finally {
      entry.remove();
    }
  }

  static Future<Uint8List> _toJpeg(Uint8List png) async {
    final decoded = img.decodePng(png)!;
    decoded.exif = img.ExifData();
    return Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
  }

  /// Writes the JPEG to `momen_share/{uuid}.jpg` in the temp folder.
  Future<File> toTempFile(Uint8List jpeg, {Directory? dir}) async {
    final base = dir ?? Directory('${(await getTemporaryDirectory()).path}/momen_share');
    if (!base.existsSync()) await base.create(recursive: true);
    final f = File('${base.path}/${uuidV4()}.jpg');
    await f.writeAsBytes(jpeg, flush: true);
    return f;
  }
}
