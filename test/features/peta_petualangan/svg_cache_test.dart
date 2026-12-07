import 'dart:convert';
import 'dart:typed_data';

import 'package:arunika_app/features/peta_petualangan/data/pp_pack.dart';
import 'package:arunika_app/features/peta_petualangan/render/svg_cache.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

Uint8List _svg(String body) => utf8.encode(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">$body</svg>',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  PpPack pack(Map<String, Uint8List> art) {
    final manifest = checkPack(bundledPackBytes()).manifest;
    return PpPack.fromManifest(manifest, (id) => art[id]);
  }

  test('parses allowed art once per id', () async {
    var loads = 0;
    final cache = SvgCache(
      pack({'pohon': _svg('<rect width="4" height="4"/>')}),
      loader: (bytes) {
        loads++;
        return vg.loadPicture(SvgBytesLoader(bytes), null);
      },
    );
    var notified = 0;
    cache.addListener(() => notified++);
    await cache.load(['pohon', 'pohon']);
    await cache.load(['pohon']);
    expect(loads, 1);
    expect(notified, 1);
    expect(cache.picture('pohon'), isNotNull);
    cache.dispose();
  });

  test('art outside the allow-list never reaches the renderer (D4)', () async {
    var loads = 0;
    final cache = SvgCache(
      pack({
        'pohon': _svg('<script>alert(1)</script>'),
        'bunga': _svg('<image href="https://evil.test/x.png"/>'),
      }),
      loader: (bytes) {
        loads++;
        throw StateError('must not load');
      },
    );
    await cache.load(['pohon', 'bunga', 'unknown']);
    expect(loads, 0);
    expect(cache.picture('pohon'), isNull);
    expect(cache.picture('bunga'), isNull);
    expect(cache.isLoaded('unknown'), isTrue);
    cache.dispose();
  });

  test('every bundled picture parses', () async {
    final bundled = bundledPack();
    final cache = SvgCache(bundled);
    await cache.load(bundled.components.keys);
    for (final id in bundled.components.keys) {
      expect(cache.picture(id), isNotNull, reason: id);
    }
    cache.dispose();
  });
}
