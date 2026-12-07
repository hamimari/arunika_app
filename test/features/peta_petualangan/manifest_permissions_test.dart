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
