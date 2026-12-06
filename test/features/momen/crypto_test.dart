import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/pin_backup.dart';
import 'package:arunika_app/features/momen/crypto/recovery_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final crypto = MomenCrypto();

  group('records', () {
    test('round trip', () async {
      final key = crypto.newFamilyKey();
      final enc = await crypto.encryptRecord(key, 1, 'r1', 'moment', 'c1', '{"a":"Halo"}');
      expect(enc.nonce.length, 24);
      final plain = await crypto.decryptRecord(key, 1, 'r1', 'moment', 'c1', enc.nonce, enc.ciphertext);
      expect(plain, '{"a":"Halo"}');
    });

    test('wrong key fails', () async {
      final enc = await crypto.encryptRecord(crypto.newFamilyKey(), 1, 'r1', 'moment', 'c1', 'x');
      expect(
        crypto.decryptRecord(crypto.newFamilyKey(), 1, 'r1', 'moment', 'c1', enc.nonce, enc.ciphertext),
        throwsA(isA<MomenCryptoException>()),
      );
    });

    test('a swapped record id fails (AAD)', () async {
      final key = crypto.newFamilyKey();
      final enc = await crypto.encryptRecord(key, 1, 'r1', 'moment', 'c1', 'x');
      expect(
        crypto.decryptRecord(key, 1, 'r2', 'moment', 'c1', enc.nonce, enc.ciphertext),
        throwsA(isA<MomenCryptoException>()),
      );
      expect(
        crypto.decryptRecord(key, 2, 'r1', 'moment', 'c1', enc.nonce, enc.ciphertext),
        throwsA(isA<MomenCryptoException>()),
      );
    });

    test('a body over 64 KiB is refused', () {
      expect(
        crypto.encryptRecord(crypto.newFamilyKey(), 1, 'r', 'moment', 'c', 'x' * 70000),
        throwsA(isA<MomenCryptoException>()),
      );
    });
  });

  group('seal to device', () {
    test('seal then open gives the family key, 105 bytes', () async {
      final device = await crypto.newDeviceKeyPair();
      final family = crypto.newFamilyKey();
      final wrapped = await crypto.sealToDevice(family, 1, device.publicKey);
      expect(wrapped.length, MomenCrypto.wrapLength);
      expect(wrapped[0], 0x01);
      expect(await crypto.openSealed(wrapped, 1, device), family);
    });

    test('another device cannot open it, nor with another key version', () async {
      final a = await crypto.newDeviceKeyPair();
      final b = await crypto.newDeviceKeyPair();
      final wrapped = await crypto.sealToDevice(crypto.newFamilyKey(), 1, a.publicKey);
      expect(crypto.openSealed(wrapped, 1, b), throwsA(isA<MomenCryptoException>()));
      expect(crypto.openSealed(wrapped, 2, a), throwsA(isA<MomenCryptoException>()));
    });

    test('device key pair is reproducible from its seed', () async {
      final a = await crypto.newDeviceKeyPair();
      final again = await crypto.deviceKeyPairFromSeed(a.seed);
      expect(again.publicKey, a.publicKey);
    });
  });

  group('letters', () {
    test('body round trip and wrong record id', () async {
      final k = crypto.newLetterKey();
      final sealed = await crypto.encryptLetterBody(k, 'L1', '{"text":"Sayang"}');
      expect(await crypto.decryptLetterBody(k, 'L1', sealed), '{"text":"Sayang"}');
      expect(crypto.decryptLetterBody(k, 'L2', sealed), throwsA(isA<MomenCryptoException>()));
    });

    test('letter key wrap with the family key', () async {
      final family = crypto.newFamilyKey();
      final k = crypto.newLetterKey();
      final w = await crypto.wrapLetterKey(family, 'L1', k);
      expect(w[0], 0x02);
      expect(await crypto.unwrapLetterKey(family, 'L1', w), k);
      expect(crypto.unwrapLetterKey(family, 'L2', w), throwsA(isA<MomenCryptoException>()));
    });
  });

  group('recovery code', () {
    late RecoveryCode code;
    setUpAll(() {
      final words = File('assets/momen/bip39_english.txt').readAsLinesSync().where((w) => w.trim().isNotEmpty).toList();
      expect(words.length, 2048);
      code = RecoveryCode(words);
    });

    test('generate then parse gives the same entropy', () {
      final (entropy, words) = code.generate();
      expect(words.length, 24);
      expect(code.parse(words.join(' ')), entropy);
      expect(code.parse('  ${words.join('   ').toUpperCase()} '), entropy);
    });

    test('known vector: 32 zero bytes', () {
      final words = code.encode(Uint8List(32));
      expect(words.take(23).toSet(), {'abandon'});
      expect(words.last, 'art');
    });

    test('bad checksum, unknown word and short input throw', () {
      final (_, words) = code.generate();
      final changed = [...words]..[23] = words[23] == 'zoo' ? 'zone' : 'zoo';
      expect(() => code.parse(changed.join(' ')), throwsA(isA<RecoveryCodeException>()));
      expect(() => code.parse('${words.take(23).join(' ')} blorp'), throwsA(isA<RecoveryCodeException>()));
      expect(() => code.parse(words.take(12).join(' ')), throwsA(isA<RecoveryCodeException>()));
    });

    test('the code unwraps the family key', () async {
      final (entropy, words) = code.generate();
      final family = crypto.newFamilyKey();
      final secret = await RecoveryCode.secretKey(entropy);
      final wrapped = await crypto.wrapFamilyKeyWithSecret(secret, family, 1);
      final back = await RecoveryCode.secretKey(code.parse(words.join(' ')));
      expect(await crypto.unwrapFamilyKeyWithSecret(back, wrapped, 1), family);
    });
  });

  group('PIN backup', () {
    final backup = PinBackup(crypto, memory: 64, iterations: 1);

    test('round trip and wrong PIN', () async {
      final family = crypto.newFamilyKey();
      final json = await backup.wrap('123456', family, 3);
      final out = await backup.unwrap('123456', json);
      expect(out.key, family);
      expect(out.keyVersion, 3);
      expect(backup.unwrap('654321', json), throwsA(isA<MomenCryptoException>()));
    });
  });
}
