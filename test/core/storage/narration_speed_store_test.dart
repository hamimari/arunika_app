import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('starts at 1x when nothing has been chosen', () async {
    SharedPreferences.setMockInitialValues({});

    expect(await NarrationSpeedStore.load(), NarrationSpeed.biasa);
  });

  test('gives back the level that was saved', () async {
    SharedPreferences.setMockInitialValues({});

    for (final speed in NarrationSpeed.values) {
      await NarrationSpeedStore.save(speed);
      expect(await NarrationSpeedStore.load(), speed);
    }
  });

  test('falls back to 1x for a stored value it does not know', () async {
    // "sedang" was a level of an earlier test build.
    SharedPreferences.setMockInitialValues({
      'dongeng_narration_speed': 'sedang',
    });

    expect(await NarrationSpeedStore.load(), NarrationSpeed.biasa);
  });

  test('each level has its name, label and rate, slowest first', () {
    expect(
      [
        for (final s in NarrationSpeed.values)
          '${s.name} ${s.label} ${s.rate} ${s.title}',
      ],
      [
        'pelan 0,75× 0.75 Pelan',
        'biasa 1× 1.0 Biasa',
        'cepat 1,25× 1.25 Cepat',
      ],
    );
  });
}
