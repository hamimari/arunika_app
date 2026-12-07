import 'dart:async';
import 'dart:typed_data';

import 'package:arunika_app/data/models/response/user_response.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_media_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Mic extends Mock implements AudioRecorder {}

UserResponse _user({String born = '2021-12-09', String name = 'Hamiz Putra'}) =>
    UserResponse.fromJson({
      'id': 'acc-1',
      'name': 'Orang tua',
      'phone_number': '',
      'email_address': 'a@example.com',
      'address': '',
      'city': '',
      'is_subscribed': true,
      'children': [
        {
          'id': 'child-1',
          'name': name,
          'date_of_birth': born,
          'gender': 'male',
        },
      ],
    });

void main() {
  setUpAll(() => registerFallbackValue(const RecordConfig()));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('family', () {
    Future<PpFamily> load(UserResponse? user) => PpFamilySource(
      profile: () async => user,
      clock: () => DateTime(2026, 12, 8),
    ).load();

    test('first name only, and the age on the day', () async {
      final family = await load(_user());
      expect(family.nickname, 'Hamiz');
      expect(family.childAge, 4, reason: 'birthday is tomorrow');
      expect((family.accountId, family.childId), ('acc-1', 'child-1'));
      expect((family.premium, family.maxClues), (true, 10));
      expect((await load(_user(born: '2021-12-08'))).childAge, 5);
    });

    test('no profile: free limits and a neutral name', () async {
      final family = await load(null);
      expect(family.nickname, 'Si kecil');
      expect(family.childAge, isNull);
      expect((family.premium, family.maxClues), (false, 3));
    });

    test('the parent label is remembered on this phone', () async {
      final source = PpFamilySource(profile: () async => null);
      expect((await source.load()).parentLabel, 'Ayah');
      await source.setParentLabel('Ibu');
      expect((await source.load()).parentLabel, 'Ibu');
    });
  });

  group('recorder', () {
    late _Mic mic;
    late StreamController<Uint8List> audio;

    setUp(() {
      mic = _Mic();
      audio = StreamController<Uint8List>();
      when(() => mic.hasPermission()).thenAnswer((_) async => true);
      when(() => mic.startStream(any())).thenAnswer((_) async => audio.stream);
      when(() => mic.stop()).thenAnswer((_) async {
        unawaited(audio.close());
        return null;
      });
      when(() => mic.cancel()).thenAnswer((_) async {});
      when(() => mic.dispose()).thenAnswer((_) async {});
    });

    test('streams AAC into memory, never to a file', () async {
      final recorder = DevicePpRecorder(create: () => mic);
      expect(await recorder.start(), isTrue);
      audio
        ..add(Uint8List.fromList([0xff, 0xf1]))
        ..add(Uint8List.fromList([1, 2]));
      expect(await recorder.stop(), [0xff, 0xf1, 1, 2]);
      final config =
          verify(() => mic.startStream(captureAny())).captured.single
              as RecordConfig;
      expect(config.encoder, AudioEncoder.aacLc);
      expect(
        (config.bitRate, config.sampleRate, config.numChannels),
        (32000, 16000, 1),
      );
      verifyNever(() => mic.start(any(), path: any(named: 'path')));
      await recorder.dispose();
    });

    test('no microphone permission, no recording', () async {
      when(() => mic.hasPermission()).thenAnswer((_) async => false);
      final recorder = DevicePpRecorder(create: () => mic);
      expect(await recorder.start(), isFalse);
      expect(await recorder.stop(), isNull);
      verifyNever(() => mic.startStream(any()));
    });

    test('cancel throws the recording away', () async {
      final recorder = DevicePpRecorder(create: () => mic);
      await recorder.start();
      audio.add(Uint8List.fromList([1]));
      await recorder.cancel();
      expect(await recorder.stop(), isNull);
      verify(() => mic.cancel()).called(1);
    });
  });
}
