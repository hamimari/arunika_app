import 'dart:convert';

import 'package:arunika_app/features/peta_petualangan/domain/svg_allow_list.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  group('svg_allow_list_test', () {
    for (final c in fixtures('svg')) {
      test(c['name'] as String, () {
        expect(
          SvgAllowList.check(
            utf8.encode(c['svg'] as String),
            maxBytes: c['max_bytes'] as int,
          ),
          c['expected'],
        );
      });
    }
  });

  test('refuses bytes that are not text', () {
    expect(SvgAllowList.check([0xff, 0xfe, 0x00]), 'not_svg');
  });
}
