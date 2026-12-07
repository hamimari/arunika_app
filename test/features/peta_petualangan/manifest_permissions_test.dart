import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  Set<String> permissions() => {
    for (final m in RegExp(
      r'<uses-permission[^>]*android:name="([^"]+)"',
    ).allMatches(manifest))
      m[1]!.split('.').last,
  };

  test('Peta Petualangan adds no permission (S17)', () {
    // The list the app had before the feature. Adding one needs a review.
    expect(permissions(), {
      'INTERNET',
      'CAMERA',
      'RECORD_AUDIO',
      'USE_BIOMETRIC',
      'WRITE_EXTERNAL_STORAGE',
      'POST_NOTIFICATIONS',
    });
    expect(manifest, isNot(contains('LOCATION')));
    expect(manifest, isNot(contains('READ_CONTACTS')));
  });

  test('the speech engine is visible on Android 11 and later', () {
    expect(manifest, contains('android.intent.action.TTS_SERVICE'));
  });

  test('maps and recordings stay out of Android backups', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    final rules = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();
    for (final part in ['cloud-backup', 'device-transfer']) {
      final block = rules.split('<$part>')[1].split('</$part>')[0];
      expect(block, contains('domain="file" path="pp_media"'));
      expect(block, contains('domain="database" path="pp.db"'));
    }
  });

  test('plain HTTP is allowed for the on-device audio proxy only', () {
    // just_audio serves decrypted recordings from 127.0.0.1.
    expect(
      manifest,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    expect(manifest, isNot(contains('usesCleartextTraffic')));
    final config = File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync();
    expect(config, isNot(contains('base-config')));
    expect(RegExp('<domain[ >]').allMatches(config), hasLength(1));
    expect(config, contains('>127.0.0.1</domain>'));
  });

  test('the feature asks for no camera, gallery or location', () {
    final sources = Directory('lib/features/peta_petualangan')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in sources) {
      final code = file.readAsStringSync();
      for (final banned in const [
        'package:camera',
        'package:image_picker',
        'package:file_picker',
        'package:geolocator',
        'package:location/',
        'permission_handler',
      ]) {
        expect(code, isNot(contains(banned)), reason: '${file.path}: $banned');
      }
    }
  });
}
