import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

class MomenMediaException implements Exception {
  final String code; // video_too_long | video_too_big | bad_image
  const MomenMediaException(this.code);

  @override
  String toString() => 'MomenMediaException($code)';
}

class ImportedPhoto {
  final MomentMedia media;

  /// EXIF `DateTimeOriginal`, JPEG only.
  final DateTime? capturedAt;
  const ImportedPhoto(this.media, this.capturedAt);
}

class _Processed {
  final Uint8List full;
  final Uint8List thumb;
  final int w;
  final int h;
  final DateTime? capturedAt;
  const _Processed(this.full, this.thumb, this.w, this.h, this.capturedAt);
}

DateTime? _exifDate(Uint8List bytes) {
  try {
    final exif = img.decodeJpgExif(bytes);
    final raw = exif?.exifIfd.data[0x9003]?.toString().trim();
    if (raw == null) return null;
    final m = RegExp(r'^(\d{4}):(\d{2}):(\d{2}) (\d{2}):(\d{2}):(\d{2})').firstMatch(raw);
    if (m == null) return null;
    int g(int i) => int.parse(m.group(i)!);
    return DateTime(g(1), g(2), g(3), g(4), g(5), g(6));
  } catch (_) {
    return null;
  }
}

_Processed _process(Uint8List bytes) {
  final captured = _exifDate(bytes);
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const MomenMediaException('bad_image');
  var image = img.bakeOrientation(decoded);
  const longest = 2560;
  final side = image.width > image.height ? image.width : image.height;
  if (side > longest) {
    image = image.width >= image.height
        ? img.copyResize(image, width: longest)
        : img.copyResize(image, height: longest);
  }
  image.exif = img.ExifData();
  final full = Uint8List.fromList(img.encodeJpg(image, quality: 85));
  final thumbSrc = image.width >= image.height
      ? img.copyResize(image, width: image.width > 512 ? 512 : image.width)
      : img.copyResize(image, height: image.height > 512 ? 512 : image.height);
  thumbSrc.exif = img.ExifData();
  final thumb = Uint8List.fromList(img.encodeJpg(thumbSrc, quality: 80));
  return _Processed(full, thumb, image.width, image.height, captured);
}

/// Photos, videos and voice notes on disk under
/// `documents/momen/{childId}/{momentId}/` (design D6).
class MomenMediaStore {
  static const maxVideoSeconds = 30;
  static const maxVideoBytes = 200 * 1024 * 1024;

  final Future<Directory> Function() _root;
  final Future<Duration> Function(File) _videoDuration;

  MomenMediaStore({
    Future<Directory> Function()? root,
    Future<Duration> Function(File)? videoDuration,
  }) : _root = root ?? getApplicationDocumentsDirectory,
       _videoDuration = videoDuration ?? _probeVideo;

  static Future<Duration> _probeVideo(File f) async {
    final c = VideoPlayerController.file(f);
    try {
      await c.initialize();
      return c.value.duration;
    } finally {
      await c.dispose();
    }
  }

  Future<Directory> momenRoot() async =>
      Directory('${(await _root()).path}/momen');

  Future<Directory> dir(String childId, String momentId) async {
    final d = Directory('${(await momenRoot()).path}/$childId/$momentId');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  Future<ImportedPhoto> importPhoto(
    Uint8List bytes,
    String childId,
    String momentId,
    int n,
  ) async {
    final p = await Isolate.run(() => _process(bytes));
    final d = await dir(childId, momentId);
    final full = File('${d.path}/$n.jpg');
    final thumb = File('${d.path}/${n}_t.jpg');
    await full.writeAsBytes(p.full, flush: true);
    await thumb.writeAsBytes(p.thumb, flush: true);
    return ImportedPhoto(
      MomentMedia(
        momentId: momentId,
        n: n,
        kind: 'photo',
        localPath: full.path,
        thumbPath: thumb.path,
        uploadState: 'pending',
        bytes: p.full.length,
        sha256: crypto.sha256.convert(p.full).toString(),
        w: p.w,
        h: p.h,
      ),
      p.capturedAt,
    );
  }

  Future<MomentMedia> importVideo(
    File source,
    String childId,
    String momentId,
    int n,
  ) async {
    if (await source.length() > maxVideoBytes) {
      throw const MomenMediaException('video_too_big');
    }
    final duration = await _videoDuration(source);
    if (duration.inSeconds > maxVideoSeconds) {
      throw const MomenMediaException('video_too_long');
    }
    final dest = File('${(await dir(childId, momentId)).path}/$n.mp4');
    await source.copy(dest.path);
    return MomentMedia(
      momentId: momentId,
      n: n,
      kind: 'video',
      localPath: dest.path,
      uploadState: 'pending',
      bytes: await dest.length(),
      sha256: crypto.sha256.convert(await dest.readAsBytes()).toString(),
      durationMs: duration.inMilliseconds,
    );
  }

  /// A recorded voice note (AAC `.m4a`) moved into the moment's folder.
  Future<MomentMedia> importVoice(
    File recorded,
    String childId,
    String momentId,
    int n,
    int durationMs,
  ) async {
    final dest = File('${(await dir(childId, momentId)).path}/$n.m4a');
    await recorded.copy(dest.path);
    return MomentMedia(
      momentId: momentId,
      n: n,
      kind: 'voice',
      localPath: dest.path,
      uploadState: 'pending',
      bytes: await dest.length(),
      sha256: crypto.sha256.convert(await dest.readAsBytes()).toString(),
      durationMs: durationMs,
    );
  }

  /// Where a voice note is recorded before it is imported.
  Future<String> voicePath(String momentId) async {
    final tmp = await getTemporaryDirectory();
    return '${tmp.path}/momen_voice_$momentId.m4a';
  }

  Future<void> deleteMoment(String childId, String momentId) async {
    final d = Directory('${(await momenRoot()).path}/$childId/$momentId');
    if (d.existsSync()) await d.delete(recursive: true);
  }

  /// A thumbnail for [bytes] saved next to a downloaded original.
  Future<String> writeThumbnail(File original) async {
    final bytes = await original.readAsBytes();
    final p = await Isolate.run(() => _process(bytes));
    final path = original.path.replaceFirst(RegExp(r'\.jpg$'), '_t.jpg');
    await File(path).writeAsBytes(p.thumb, flush: true);
    return path;
  }

  /// Saves a downloaded original and returns its thumb path.
  Future<({String path, String thumb})> saveDownloaded(
    Uint8List bytes,
    String childId,
    String momentId,
    int n,
  ) async {
    final f = File('${(await dir(childId, momentId)).path}/$n.jpg');
    await f.writeAsBytes(bytes, flush: true);
    return (path: f.path, thumb: await writeThumbnail(f));
  }

  File? fileFor(MomentMedia m) {
    final p = m.localPath;
    if (p == null) return null;
    final f = File(p);
    return f.existsSync() ? f : null;
  }

  File? thumbFor(MomentMedia m) {
    final p = m.thumbPath ?? m.localPath;
    if (p == null) return null;
    final f = File(p);
    return f.existsSync() ? f : null;
  }
}
