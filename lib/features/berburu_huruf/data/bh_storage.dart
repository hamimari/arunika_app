import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/core/logger/app_logger.dart';

/// Berburu Huruf files in app documents: the word pack, the quota token, the
/// sync queue and each child's Kamus with its photos. Photos never leave the
/// phone from here.
class BhStorage {
  final Future<Directory> Function() _root;

  BhStorage(this._root);

  Future<File> _file(String name) async {
    final f = File('${(await _root()).path}/bh/$name');
    await f.parent.create(recursive: true);
    return f;
  }

  Future<Object?> readJson(String name) async {
    try {
      final f = await _file(name);
      if (!await f.exists()) return null;
      return jsonDecode(await f.readAsString());
    } catch (e) {
      AppLogger.warning('Unreadable $name', name: 'Berburu', error: e);
      return null;
    }
  }

  Future<void> writeJson(String name, Object value) async {
    final f = await _file(name);
    // Write aside then rename, so a crash never leaves half a file.
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(f.path);
  }

  /// Copies [sourcePath] as the child's photo of [wordId].
  Future<String> savePhoto(
    String childId,
    int wordId,
    String sourcePath,
  ) async {
    final f = await _file('photos/$childId/$wordId.jpg');
    await File(sourcePath).copy(f.path);
    return f.path;
  }

  /// Removes everything Berburu Huruf keeps on this phone.
  Future<void> deleteAll() async {
    final dir = Directory('${(await _root()).path}/bh');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> deletePhotos(String childId) async {
    final dir = Directory('${(await _root()).path}/bh/photos/$childId');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
