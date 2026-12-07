import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// The files shared byte for byte with the backend, which pins the same hashes
/// in petualangan/fixtures_pin_test.go. Copy new ones with
/// scripts/sync-pp-fixtures.sh.
const ppFixtureSha256 = {
  'test/fixtures/pp/validator_fixtures.json':
      'cd37a0a8b3f47f2a27d35ddf75f52d580c5c0ea4d6d5bbde0a161a248b38c18b',
  'test/fixtures/pp/clue_filter_fixtures.json':
      '3f39707560fab4880f4deabc7449d98d14c73ff098325cc87fb6d742d844243e',
  'test/fixtures/pp/doc_fixtures.json':
      '4ce456001d3a84acfc84da854bb3e9e3d8e56c03d8d960f8143c103593f62c64',
  'test/fixtures/pp/svg_fixtures.json':
      '0f6a8a0c23f09cd42dc36933b3208b3db6b9d8ffddff93972802a830277baa6a',
  'test/fixtures/pp/merge_fixtures.json':
      '49ebba81b83a2af78c8a38a7a7ca407a4d0a73ad8b5beb43cc70b9271d1a03da',
  'assets/pp/clue_filter_words.json':
      '3ecdc37cc1838611ca2ad7903daee8fc4c7e92c0eed3985acb239382a5335c0b',
};

void main() {
  test('shared fixtures are byte for byte the backend copies', () {
    expect(ppFixtureSha256, hasLength(6));
    for (final entry in ppFixtureSha256.entries) {
      final bytes = File(entry.key).readAsBytesSync();
      expect(
        sha256.convert(bytes).toString(),
        entry.value,
        reason: '${entry.key} changed: update both pin maps',
      );
    }
  });
}
