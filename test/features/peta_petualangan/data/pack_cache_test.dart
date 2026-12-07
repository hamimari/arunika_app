import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/domain/doc_validator.dart';
import 'package:arunika_app/features/peta_petualangan/domain/svg_allow_list.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

const _art =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<rect width="20" height="20"/></svg>';

Map<String, dynamic> _component(
  String id,
  List<int> bytes, {
  bool visible = true,
}) => {
  'id': id,
  'name': id,
  'grp': 'alam',
  'app_tab': 'gambar',
  'layer': 'luar',
  'w': 1,
  'h': 1,
  'visible': visible,
  'sort': 10,
  'svg': 'svg/$id.svg',
  'sha256': sha256.convert(bytes).toString(),
};

/// A pack zip; [extra] adds raw entries, [rename] changes entry names after
/// zipping, which the zip writer would not let us do.
Uint8List _zip({
  int version = 1,
  Map<String, bool> components = const {'pohon': true},
  Map<String, List<int>> extra = const {},
  String art = _art,
  Map<String, dynamic> Function(Map<String, dynamic>)? edit,
}) {
  final bytes = utf8.encode(art);
  var manifest = <String, dynamic>{
    'pack': 'komponen',
    'version': version,
    'components': [
      for (final c in components.entries)
        _component(c.key, bytes, visible: c.value),
    ],
    'bases': <Object>[],
    'templates': <Object>[],
  };
  if (edit != null) manifest = edit(manifest);
  final archive = Archive()
    ..addFile(
      ArchiveFile.bytes('manifest.json', utf8.encode(jsonEncode(manifest))),
    );
  for (final id in components.keys) {
    archive.addFile(ArchiveFile.bytes('svg/$id.svg', bytes));
  }
  for (final e in extra.entries) {
    archive.addFile(ArchiveFile.bytes(e.key, e.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// Rewrites an entry name in place (same length), in both zip headers.
Uint8List _rename(Uint8List zip, String from, String to) {
  expect(to.length, from.length);
  final out = Uint8List.fromList(zip);
  final needle = ascii.encode(from);
  var found = 0;
  for (var i = 0; i + needle.length <= out.length; i++) {
    var same = true;
    for (var j = 0; j < needle.length && same; j++) {
      same = out[i + j] == needle[j];
    }
    // The manifest text also names svg files; headers are binary around them.
    if (same && !(i > 0 && out[i - 1] == 0x22)) {
      out.setRange(i, i + needle.length, ascii.encode(to));
      found++;
    }
  }
  expect(found, greaterThanOrEqualTo(1));
  return out;
}

Matcher _rejected(String reason) =>
    throwsA(isA<PackRejected>().having((e) => e.reason, 'reason', reason));

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  late Directory root;
  late PpDb db;
  late FakeServer server;
  var now = DateTime(2026, 12, 8, 8);
  var wifi = true;

  PackCache cache() => PackCache(
    api: server.api(),
    db: db,
    root: () async => root,
    bundle: _Bundle(),
    onWifi: () async => wifi,
    clock: () => now,
  );

  /// Serves [zip] as the latest pack, with overridable metadata.
  void publish(Uint8List zip, int version, {String? hash, int? size}) {
    server.handle = (call) {
      if (call.path == '/pp/packs/latest') {
        return Reply.data({
          'version': version,
          'url': '$apiBase/packs/v$version.zip',
          'sha256': hash ?? sha256.convert(zip).toString(),
          'size_bytes': size ?? zip.length,
        });
      }
      return Reply(200, zip);
    };
  }

  setUp(() {
    root = Directory('${tempDir().path}/packs');
    db = memoryDb();
    server = FakeServer();
    now = DateTime(2026, 12, 8, 8);
    wifi = true;
  });

  tearDown(() async {
    await db.close();
    if (root.parent.existsSync()) root.parent.deleteSync(recursive: true);
  });

  test('installs the bundled pack with every component and template', () async {
    final pack = await cache().current();
    expect(pack.version, 0);
    expect(pack.components, hasLength(32));
    expect(pack.baseKinds, hasLength(3));
    expect(pack.templates.map((t) => t.id), [
      'rumah_halaman',
      'dalam_rumah',
      'halaman',
      'sekolah',
    ]);
    expect(pack.template('sekolah')!.premium, isTrue);
    expect(
      pack.components.values.where((c) => c.unsafe).map((c) => c.id).toSet(),
      {'kolam', 'jalan_raya', 'kompor', 'bak_mandi', 'tangga'},
    );
    expect(
      pack.components.values.where((c) => c.blocking).map((c) => c.id).toSet(),
      {'lemari', 'kulkas'},
    );
    for (final id in [...pack.components.keys, ...pack.baseKinds.keys]) {
      expect(
        SvgAllowList.check(pack.svg(id)!, maxBytes: 81920),
        isNull,
        reason: id,
      );
    }
    for (final t in pack.templates) {
      expect(
        DocValidator.validate(t.doc, pack: pack.components, template: true),
        isEmpty,
        reason: t.id,
      );
    }
  });

  test('installs newer pack', () async {
    final packs = cache();
    await packs.current();
    publish(_zip(version: 4), 4);
    expect(await packs.check(), isTrue);
    expect((await packs.current()).version, 4);
    expect(await packs.versions(), [4, 0]);
  });

  test('keeps the newest two downloads and the bundled pack', () async {
    final packs = cache();
    await packs.current();
    for (final v in [1, 2, 3]) {
      await packs.install(_zip(version: v));
    }
    expect(await packs.versions(), [3, 2, 0]);
  });

  test('checks at most every six hours, and downloads on Wi-Fi', () async {
    final packs = cache();
    await packs.current();
    publish(_zip(version: 2), 2);
    wifi = false;
    expect(await packs.check(), isFalse);
    // A map needs it: fetched on any network.
    expect(await packs.check(needed: true), isTrue);

    server.calls.clear();
    now = now.add(const Duration(hours: 1));
    expect(await packs.check(), isFalse);
    expect(server.calls, isEmpty);
    now = now.add(const Duration(hours: 6));
    await packs.check();
    expect(server.lines, ['GET /pp/packs/latest']);
    await packs.check(force: true);
    expect(server.calls, hasLength(2));
  });

  test('no published pack and no network change nothing', () async {
    final packs = cache();
    await packs.current();
    server.handle = (_) => Reply.data(null);
    expect(await packs.check(force: true), isFalse);
    server.offline = true;
    expect(await packs.check(force: true), isFalse);
    expect(await packs.versions(), [0]);
  });

  test('hidden component still renders', () async {
    final packs = cache();
    await packs.install(
      _zip(version: 1, components: {'pohon': false, 'bangku': true}),
    );
    final pack = await packs.current();
    expect(pack.offered('gambar', 'luar').map((c) => c.id), ['bangku']);
    expect(pack.components['pohon'], isNotNull);
    expect(pack.svg('pohon'), isNotNull);
  });

  test('round trip v1→v2 renders hidden component', () async {
    final packs = cache();
    await packs.install(_zip(version: 1));
    expect((await packs.current()).offered('gambar', 'luar'), hasLength(1));
    await packs.install(_zip(version: 2, components: {'pohon': false}));
    final v2 = await packs.current();
    expect(v2.version, 2);
    expect(v2.offered('gambar', 'luar'), isEmpty);
    expect(v2.svg('pohon'), isNotNull);
  });

  group('refuses the whole pack', () {
    Future<void> refused(Uint8List zip, String reason) async {
      final packs = cache();
      await expectLater(packs.install(zip), _rejected(reason));
      expect(await packs.versions(), isEmpty);
      // Nothing was written outside the pack folder either.
      expect(File('${root.parent.path}/evil.svg').existsSync(), isFalse);
    }

    test('zip_slip', () async {
      await refused(
        _zip(
          extra: {
            '../evil.svg': [1],
          },
        ),
        'bad_name',
      );
      await refused(
        _rename(
          _zip(
            extra: {
              'svg/aaaaaaaa.svg': [1],
            },
          ),
          'svg/aaaaaaaa.svg',
          'svg/../../ev.svg',
        ),
        'bad_name',
      );
    });

    test('absolute_path', () async {
      await refused(
        _rename(
          _zip(
            extra: {
              'svg/aaaa.svg': [1],
            },
          ),
          'svg/aaaa.svg',
          '/etc/pwn.svg',
        ),
        'bad_name',
      );
    });

    test('backslash', () async {
      await refused(
        _rename(
          _zip(
            extra: {
              'svg/aaaa.svg': [1],
            },
          ),
          'svg/aaaa.svg',
          r'svg\aaaa.svg',
        ),
        'bad_name',
      );
    });

    test('dir_entry', () async {
      await refused(
        _rename(_zip(extra: {'svgx': <int>[]}), 'svgx', 'svg/'),
        'bad_name',
      );
    });

    test('too_many_entries', () async {
      await refused(
        _zip(
          extra: {
            for (var i = 0; i < 200; i++) 'svg/x$i.svg': [1],
          },
        ),
        'too_many_entries',
      );
    });

    test('entry_too_big', () async {
      await refused(
        _zip(extra: {'svg/big.svg': Uint8List(100 * 1024 + 1)}),
        'entry_too_big',
      );
    });

    test('zip_bomb_total', () async {
      await refused(
        _zip(
          extra: {
            for (var i = 0; i < 90; i++) 'svg/z$i.svg': Uint8List(100 * 1024),
          },
        ),
        'zip_bomb_total',
      );
    });

    test('an entry lying about its size is cut off', () async {
      final zip = _zip(extra: {'svg/liar.svg': Uint8List(600 * 1024)});
      // Rewrite the claimed uncompressed size to something small.
      final out = Uint8List.fromList(zip);
      final view = ByteData.sublistView(out);
      for (var i = 0; i + 4 <= out.length; i++) {
        final signature = view.getUint32(i, Endian.little);
        final offset = signature == 0x02014b50
            ? 24
            : (signature == 0x04034b50 ? 22 : null);
        if (offset != null &&
            view.getUint32(i + offset, Endian.little) == 600 * 1024) {
          view.setUint32(i + offset, 10, Endian.little);
        }
      }
      await refused(out, 'entry_too_big');
    });

    test('duplicate_name', () async {
      await refused(
        _rename(
          _zip(components: {'pohon': true, 'semak': true}),
          'svg/semak.svg',
          'svg/pohon.svg',
        ),
        'duplicate_name',
      );
    });

    test('svg_hash_mismatch', () async {
      await refused(
        _zip(
          edit: (m) {
            (m['components'] as List).first['sha256'] = 'a' * 64;
            return m;
          },
        ),
        'svg_hash_mismatch',
      );
    });

    test('bad_svg_rejected_pack', () async {
      await refused(
        _zip(
          art:
              '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1">'
              '<script>alert(1)</script></svg>',
        ),
        'bad_svg_rejected_pack',
      );
    });

    test('hash_mismatch', () async {
      final packs = cache();
      await packs.current();
      publish(_zip(version: 3), 3, hash: 'b' * 64);
      expect(await packs.check(force: true), isFalse);
      expect(await packs.versions(), [0]);
      await expectLater(
        packs.downloadAndInstall(
          PpPackInfo(
            version: 3,
            url: '$apiBase/p.zip',
            sha256: 'b' * 64,
            sizeBytes: _zip(version: 3).length,
          ),
        ),
        _rejected('hash_mismatch'),
      );
    });

    test('wrong size, wrong version, too large and not a zip', () async {
      final packs = cache();
      await packs.current();
      final zip = _zip(version: 3);
      PpPackInfo info({int version = 3, int? size}) => PpPackInfo(
        version: version,
        url: '$apiBase/p.zip',
        sha256: sha256.convert(zip).toString(),
        sizeBytes: size ?? zip.length,
      );
      publish(zip, 3);
      await expectLater(
        packs.downloadAndInstall(info(size: 5)),
        _rejected('size_mismatch'),
      );
      await expectLater(
        packs.downloadAndInstall(info(version: 9)),
        _rejected('version_mismatch'),
      );
      await expectLater(
        packs.downloadAndInstall(info(size: 4 * 1024 * 1024)),
        _rejected('too_large'),
      );
      expect(await packs.versions(), [0]);
      await expectLater(
        packs.install(Uint8List.fromList([1, 2, 3])),
        _rejected('not_zip'),
      );
    });

    test('no manifest and a bad manifest', () async {
      await refused(
        _rename(_zip(), 'manifest.json', 'svg/maaaa.svg'),
        'no_manifest',
      );
      await refused(_zip(edit: (m) => {...m, 'pack': 'other'}), 'bad_manifest');
      await refused(
        _zip(
          edit: (m) {
            (m['components'] as List).first['svg'] = 'svg/other.svg';
            return m;
          },
        ),
        'bad_manifest',
      );
    });
  });

  test('wipe removes downloads; the bundled pack comes back', () async {
    final packs = cache();
    await packs.install(_zip(version: 5));
    await packs.wipe();
    expect(root.existsSync(), isFalse);
    expect((await packs.current()).version, 0);
  });
}
