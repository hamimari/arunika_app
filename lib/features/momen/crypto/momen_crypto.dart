import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class MomenCryptoException implements Exception {
  final String message;
  const MomenCryptoException(this.message);

  @override
  String toString() => 'MomenCryptoException: $message';
}

/// X25519 key pair of this device.
class DeviceKeyPair {
  final Uint8List seed;
  final Uint8List publicKey;
  const DeviceKeyPair(this.seed, this.publicKey);
}

/// All Momen cryptography (design D3): XChaCha20-Poly1305 for records, a
/// sealed box (X25519 + HKDF-SHA256 + XChaCha20-Poly1305) to hand the family
/// key to a device, and HKDF for the recovery code.
class MomenCrypto {
  static const wrapVersion = 0x01;
  static const secretVersion = 0x02;
  static const wrapLength = 105;

  final Xchacha20 _aead = Xchacha20.poly1305Aead();
  final X25519 _x25519 = X25519();
  final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  Uint8List _random(int n) => Uint8List.fromList(SecretKeyData.random(length: n).bytes);

  Uint8List newFamilyKey() => _random(32);

  Uint8List newLetterKey() => _random(32);

  Future<DeviceKeyPair> newDeviceKeyPair() async {
    final seed = _random(32);
    return deviceKeyPairFromSeed(seed);
  }

  Future<DeviceKeyPair> deviceKeyPairFromSeed(Uint8List seed) async {
    final pair = await _x25519.newKeyPairFromSeed(seed);
    final pk = await pair.extractPublicKey();
    return DeviceKeyPair(seed, Uint8List.fromList(pk.bytes));
  }

  Uint8List _aad(String s) => Uint8List.fromList(utf8.encode(s));

  Future<Uint8List> _seal(
    Uint8List key,
    Uint8List nonce,
    List<int> clear,
    Uint8List aad,
  ) async {
    final box = await _aead.encrypt(
      clear,
      secretKey: SecretKey(key),
      nonce: nonce,
      aad: aad,
    );
    return Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
  }

  Future<Uint8List> _open(
    Uint8List key,
    Uint8List nonce,
    Uint8List ctAndTag,
    Uint8List aad,
  ) async {
    if (ctAndTag.length < 16) throw const MomenCryptoException('too short');
    final split = ctAndTag.length - 16;
    try {
      final clear = await _aead.decrypt(
        SecretBox(
          ctAndTag.sublist(0, split),
          nonce: nonce,
          mac: Mac(ctAndTag.sublist(split)),
        ),
        secretKey: SecretKey(key),
        aad: aad,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const MomenCryptoException('authentication failed');
    }
  }

  String _wrapAad(int keyVersion) => 'momen-family-key|v$keyVersion';

  Future<SecretKey> _wrapKey(
    SecretKey shared,
    Uint8List ephPk,
    Uint8List devicePk,
  ) => _hkdf.deriveKey(
    secretKey: shared,
    nonce: [...ephPk, ...devicePk],
    info: utf8.encode('arunika-momen-wrap-v1'),
  );

  /// `0x01 ‖ eph_pk(32) ‖ nonce(24) ‖ ct+tag(48)` = 105 bytes.
  Future<Uint8List> sealToDevice(
    Uint8List familyKey,
    int keyVersion,
    Uint8List devicePk,
  ) async {
    final eph = await _x25519.newKeyPair();
    final ephPk = Uint8List.fromList((await eph.extractPublicKey()).bytes);
    final shared = await _x25519.sharedSecretKey(
      keyPair: eph,
      remotePublicKey: SimplePublicKey(devicePk, type: KeyPairType.x25519),
    );
    final k = await _wrapKey(shared, ephPk, devicePk);
    final nonce = _random(24);
    final ct = await _seal(
      Uint8List.fromList(await k.extractBytes()),
      nonce,
      familyKey,
      _aad(_wrapAad(keyVersion)),
    );
    return Uint8List.fromList([wrapVersion, ...ephPk, ...nonce, ...ct]);
  }

  Future<Uint8List> openSealed(
    Uint8List wrapped,
    int keyVersion,
    DeviceKeyPair device,
  ) async {
    if (wrapped.length != wrapLength || wrapped[0] != wrapVersion) {
      throw const MomenCryptoException('bad wrapped key');
    }
    final ephPk = wrapped.sublist(1, 33);
    final nonce = wrapped.sublist(33, 57);
    final ct = wrapped.sublist(57);
    final pair = await _x25519.newKeyPairFromSeed(device.seed);
    final shared = await _x25519.sharedSecretKey(
      keyPair: pair,
      remotePublicKey: SimplePublicKey(ephPk, type: KeyPairType.x25519),
    );
    final k = await _wrapKey(shared, ephPk, device.publicKey);
    return _open(
      Uint8List.fromList(await k.extractBytes()),
      nonce,
      ct,
      _aad(_wrapAad(keyVersion)),
    );
  }

  String _recordAad(String id, String kind, String childId, int keyVersion) =>
      '$id|$kind|$childId|$keyVersion';

  Future<({Uint8List nonce, Uint8List ciphertext})> encryptRecord(
    Uint8List key,
    int keyVersion,
    String id,
    String kind,
    String childId,
    String bodyJson,
  ) async {
    final bytes = utf8.encode(bodyJson);
    if (bytes.length > 65536 - 16) {
      throw const MomenCryptoException('record too large');
    }
    final nonce = _random(24);
    final ct = await _seal(
      key,
      nonce,
      bytes,
      _aad(_recordAad(id, kind, childId, keyVersion)),
    );
    return (nonce: nonce, ciphertext: ct);
  }

  Future<String> decryptRecord(
    Uint8List key,
    int keyVersion,
    String id,
    String kind,
    String childId,
    Uint8List nonce,
    Uint8List ciphertext,
  ) async => utf8.decode(
    await _open(
      key,
      nonce,
      ciphertext,
      _aad(_recordAad(id, kind, childId, keyVersion)),
    ),
  );

  /// `0x02 ‖ nonce(24) ‖ ct+tag`.
  Future<Uint8List> wrapWithSecret(
    Uint8List secret32,
    Uint8List plain,
    String aad,
  ) async {
    final nonce = _random(24);
    final ct = await _seal(secret32, nonce, plain, _aad(aad));
    return Uint8List.fromList([secretVersion, ...nonce, ...ct]);
  }

  Future<Uint8List> unwrapWithSecret(
    Uint8List secret32,
    Uint8List wrapped,
    String aad,
  ) async {
    if (wrapped.length < 1 + 24 + 16 || wrapped[0] != secretVersion) {
      throw const MomenCryptoException('bad wrapped secret');
    }
    return _open(
      secret32,
      wrapped.sublist(1, 25),
      wrapped.sublist(25),
      _aad(aad),
    );
  }

  /// Family key wrapped with the recovery secret.
  Future<Uint8List> wrapFamilyKeyWithSecret(
    Uint8List secret,
    Uint8List familyKey,
    int keyVersion,
  ) => wrapWithSecret(secret, familyKey, _wrapAad(keyVersion));

  Future<Uint8List> unwrapFamilyKeyWithSecret(
    Uint8List secret,
    Uint8List wrapped,
    int keyVersion,
  ) => unwrapWithSecret(secret, wrapped, _wrapAad(keyVersion));

  // Letters -----------------------------------------------------------------

  /// base64(nonce ‖ ct+tag) of the letter body under the letter key.
  Future<String> encryptLetterBody(
    Uint8List letterKey,
    String recordId,
    String bodyJson,
  ) async {
    final nonce = _random(24);
    final ct = await _seal(
      letterKey,
      nonce,
      utf8.encode(bodyJson),
      _aad('letter-body|$recordId'),
    );
    return base64.encode([...nonce, ...ct]);
  }

  Future<String> decryptLetterBody(
    Uint8List letterKey,
    String recordId,
    String sealed,
  ) async {
    final raw = Uint8List.fromList(base64.decode(sealed));
    if (raw.length < 24 + 16) throw const MomenCryptoException('too short');
    return utf8.decode(
      await _open(
        letterKey,
        raw.sublist(0, 24),
        raw.sublist(24),
        _aad('letter-body|$recordId'),
      ),
    );
  }

  Future<Uint8List> wrapLetterKey(
    Uint8List familyKey,
    String recordId,
    Uint8List letterKey,
  ) => wrapWithSecret(familyKey, letterKey, 'letter|$recordId');

  Future<Uint8List> unwrapLetterKey(
    Uint8List familyKey,
    String recordId,
    Uint8List wrapped,
  ) => unwrapWithSecret(familyKey, wrapped, 'letter|$recordId');

  /// Encrypts a short text (the Google account e-mail) under the family key.
  Future<Uint8List> encryptShort(
    Uint8List key,
    String aad,
    String text,
  ) => wrapWithSecret(key, Uint8List.fromList(utf8.encode(text)), aad);

  Future<String> decryptShort(Uint8List key, String aad, Uint8List ct) async =>
      utf8.decode(await unwrapWithSecret(key, ct, aad));
}
