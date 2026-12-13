import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('starts at Sedang when nothing has been chosen', () async {
    SharedPreferences.setMockInitialValues({});

    expect(await NarrationSpeedStore.load(), NarrationSpeed.sedang);
  });

  test('gives back the level that was saved', () async {
    SharedPreferences.setMockInitialValues({});

    for (final speed in NarrationSpeed.values) {
      await NarrationSpeedStore.save(speed);
      expect(await NarrationSpeedStore.load(), speed);
    }
  });

  test('falls back to Sedang for a stored value it does not know', () async {
    SharedPreferences.setMockInitialValues({
      'dongeng_narration_speed': 'turbo',
    });

    expect(await NarrationSpeedStore.load(), NarrationSpeed.sedang);
  });

  test('levels cycle Normal, Sedang, Pelan and back', () {
    expect(NarrationSpeed.normal.next, NarrationSpeed.sedang);
    expect(NarrationSpeed.sedang.next, NarrationSpeed.pelan);
    expect(NarrationSpeed.pelan.next, NarrationSpeed.normal);
  });

  test('each level has its label and rate', () {
    expect(
      [for (final s in NarrationSpeed.values) '${s.label} ${s.rate}'],
      ['Normal 1.0', 'Sedang 0.9', 'Pelan 0.75'],
    );
  });
}
