import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'package:archive/archive.dart'
    show InputMemoryStream, ZipDirectory, ZipFileHeader;
import 'package:crypto/crypto.dart' show sha256;

import '../domain/component.dart';
import '../domain/svg_allow_list.dart';
import 'pp_models.dart';

/// Why a pack zip was refused.
class PackRejected implements Exception {
  final String reason;

  const PackRejected(this.reason);

  @override
  String toString() => 'PackRejected($reason)';
}

/// An installed (or in-memory) component pack.
class PpPack {
  final int version;
  final PackMeta components;
  final Map<String, String> baseKinds;
  final List<PpTemplate> templates;

  /// Artwork of a component or base; null when the pack has none.
  final Uint8List? Function(String id) svg;

  PpPack({
    required this.version,
    required this.components,
    this.baseKinds = const {},
    this.templates = const [],
    required this.svg,
  });

  factory PpPack.fromManifest(Json manifest, Uint8List? Function(String) svg) =>
      PpPack(
        version: (manifest['version'] as num).toInt(),
        components: {
          for (final c in asJsonList(manifest['components']))
            c['id'] as String: ComponentMeta.fromJson(c),
        },
        baseKinds: {
          for (final b in asJsonList(manifest['bases']))
            b['id'] as String: b['kind'] as String? ?? '',
        },
        templates: [
          for (final t in asJsonList(manifest['templates']))
            PpTemplate.fromJson(t),
        ],
        svg: svg,
      );

  PpTemplate? template(String id) {
    for (final t in templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Components offered in the picker for a tab on a layer, in library order.
  List<ComponentMeta> offered(String tab, String layerId) =>
      components.values
          .where((c) => c.visible && c.appTab == tab && c.allowedOn(layerId))
          .toList()
        ..sort((a, b) => a.sort.compareTo(b.sort));
}

/// Limits of design D-PACK.
class PackLimits {
  static const zipBytes = 3 * 1024 * 1024;
  static const entries = 200;
  static const entryBytes = 100 * 1024;
  static const manifestBytes = 512 * 1024;
  static const totalBytes = 8 * 1024 * 1024;
}

final _entryName = RegExp(r'^(manifest\.json|svg/[a-z][a-z0-9_]{1,31}\.svg)$');

class _Bounded implements Sink<List<int>> {
  final int max;
  final out = BytesBuilder(copy: false);

  _Bounded(this.max);

  @override
  void add(List<int> chunk) {
    if (out.length + chunk.length > max) {
      throw const PackRejected('entry_too_big');
    }
    out.add(chunk);
  }

  @override
  void close() {}
}

/// Inflates at most [max] bytes, whatever size the zip claims.
Uint8List _inflate(Uint8List data, int max) {
  final sink = _Bounded(max);
  final input = ZLibDecoder(raw: true).startChunkedConversion(sink);
  // Small steps so a bomb is stopped long before it is fully expanded.
  for (var at = 0; at < data.length; at += 256) {
    input.add(
      Uint8List.sublistView(
        data,
        at,
        at + 256 > data.length ? data.length : at + 256,
      ),
    );
  }
  input.close();
  return sink.out.takeBytes();
}

/// Reads a pack zip into entry name → bytes, refusing the whole zip on any
/// rule of design D-PACK. Pure, so it can run in a background isolate.
Map<String, Uint8List> readPackZip(Uint8List zip) {
  if (zip.length > PackLimits.zipBytes) throw const PackRejected('too_large');
  final directory = ZipDirectory();
  final List<ZipFileHeader> headers;
  try {
    headers = directory
        .headers(InputMemoryStream(zip), files: false)
        .take(PackLimits.entries + 1)
        .toList();
  } catch (_) {
    throw const PackRejected('not_zip');
  }
  if (headers.length > PackLimits.entries) {
    throw const PackRejected('too_many_entries');
  }
  if (headers.isEmpty ||
      headers.length != directory.totalCentralDirectoryEntries) {
    throw const PackRejected('not_zip');
  }
  final out = <String, Uint8List>{};
  var total = 0;
  final view = ByteData.sublistView(zip);
  for (final h in headers) {
    final name = h.filename;
    if (!_entryName.hasMatch(name)) throw const PackRejected('bad_name');
    if (out.containsKey(name)) throw const PackRejected('duplicate_name');
    final max = name == 'manifest.json'
        ? PackLimits.manifestBytes
        : PackLimits.entryBytes;
    if (h.uncompressedSize > max) throw const PackRejected('entry_too_big');
    final at = h.localHeaderOffset;
    if (at < 0 || at + 30 > zip.length) throw const PackRejected('not_zip');
    final start =
        at +
        30 +
        view.getUint16(at + 26, Endian.little) +
        view.getUint16(at + 28, Endian.little);
    final end = start + h.compressedSize;
    if (h.compressedSize < 0 || end > zip.length) {
      throw const PackRejected('not_zip');
    }
    final raw = Uint8List.sublistView(zip, start, end);
    final Uint8List bytes;
    if (h.compressionMethod == 0) {
      if (raw.length > max) throw const PackRejected('entry_too_big');
      bytes = Uint8List.fromList(raw);
    } else if (h.compressionMethod == 8) {
      try {
        bytes = _inflate(raw, max);
      } on FormatException {
        throw const PackRejected('not_zip');
      }
    } else {
      throw const PackRejected('not_zip');
    }
    total += bytes.length;
    if (total > PackLimits.totalBytes) {
      throw const PackRejected('zip_bomb_total');
    }
    out[name] = bytes;
  }
  return out;
}

/// A checked pack ready to write: the manifest and artwork keyed by the
/// validated id.
class CheckedPack {
  final Json manifest;
  final Map<String, Uint8List> svg;

  const CheckedPack(this.manifest, this.svg);

  int get version => (manifest['version'] as num).toInt();
}

final _id = RegExp(r'^[a-z][a-z0-9_]{1,31}$');

/// Whether [id] may name a file inside a pack.
bool isPackId(String id) => _id.hasMatch(id);

/// Reads the zip and checks the manifest, every artwork hash and the SVG
/// allow-list. Any failure refuses the whole pack.
CheckedPack checkPack(Uint8List zip) {
  final entries = readPackZip(zip);
  final raw = entries['manifest.json'];
  if (raw == null) throw const PackRejected('no_manifest');
  final Json manifest;
  final svg = <String, Uint8List>{};
  try {
    manifest = asJson(jsonDecode(utf8.decode(raw)));
    if (manifest['pack'] != 'komponen' || (manifest['version'] as int) < 0) {
      throw const PackRejected('bad_manifest');
    }
    for (final (list, max) in [
      (asJsonList(manifest['components']), SvgAllowList.componentMaxBytes),
      (asJsonList(manifest['bases']), SvgAllowList.baseMaxBytes),
    ]) {
      for (final entry in list) {
        final id = entry['id'] as String;
        if (!_id.hasMatch(id)) throw const PackRejected('bad_manifest');
        final name = entry['svg'] as String?;
        if (name == null || name.isEmpty) continue;
        final bytes = entries[name];
        if (name != 'svg/$id.svg' || bytes == null) {
          throw const PackRejected('bad_manifest');
        }
        if (sha256.convert(bytes).toString() != entry['sha256']) {
          throw const PackRejected('svg_hash_mismatch');
        }
        if (SvgAllowList.check(bytes, maxBytes: max) != null) {
          throw const PackRejected('bad_svg_rejected_pack');
        }
        svg[id] = bytes;
      }
    }
    // Refuse a manifest the app cannot read before anything is written.
    PpPack.fromManifest(manifest, (_) => null);
  } on PackRejected {
    rethrow;
  } catch (_) {
    throw const PackRejected('bad_manifest');
  }
  return CheckedPack(manifest, svg);
}
