import 'package:arunika_app/features/peta_petualangan/data/pp_media_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mocktail/mocktail.dart';

class _Tts extends Mock implements FlutterTts {}

void main() {
  late _Tts device;

  setUp(() {
    device = _Tts();
    when(() => device.stop()).thenAnswer((_) async => 1);
    when(() => device.speak(any())).thenAnswer((_) async => 1);
    when(() => device.setLanguage(any())).thenAnswer((_) async => 1);
  });

  test('reads aloud in Indonesian', () async {
    when(
      () => device.isLanguageAvailable('id-ID'),
    ).thenAnswer((_) async => true);
    final tts = DevicePpTts(create: () => device);
    await tts.speak('Sekarang giliran Ayah!');
    verify(() => device.setLanguage('id-ID')).called(1);
    verify(() => device.speak('Sekarang giliran Ayah!')).called(1);
  });

  test('no voice falls back to text', () async {
    when(
      () => device.isLanguageAvailable('id-ID'),
    ).thenAnswer((_) async => false);
    final tts = DevicePpTts(create: () => device);
    expect(await tts.available(), isFalse);
    await tts.speak('Sekarang giliran Ayah!');
    verifyNever(() => device.speak(any()));
  });

  test('a phone without a speech engine never throws', () async {
    final tts = DevicePpTts(create: () => throw StateError('no engine'));
    expect(await tts.available(), isFalse);
    await tts.speak('halo');
    await tts.stop();
  });
}
