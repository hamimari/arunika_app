import 'dart:convert';
import 'dart:typed_data';

import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:cryptography/cryptography.dart';

/// The family key wrapped with a key derived from the PIN Momen (Argon2id),
/// kept in the family's Google Drive `appDataFolder`.
class PinBackup {
  static const defaultMemory = 65536; // KiB
  static const defaultIterations = 3;

  final MomenCrypto crypto;

  /// Overridable so tests need not spend 64 MiB.
  final int memory;
  final int iterations;

  PinBackup(this.crypto, {this.memory = defaultMemory, this.iterations = defaultIterations});

  Future<Uint8List> _derive(String pin, Uint8List salt, int m, int t) async {
    final k = await Argon2id(
      memory: m,
      parallelism: 1,
      iterations: t,
      hashLength: 32,
    ).deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    return Uint8List.fromList(await k.extractBytes());
  }

  Future<String> wrap(String pin, Uint8List familyKey, int keyVersion) async {
    final salt = Uint8List.fromList(SecretKeyData.random(length: 16).bytes);
    final key = await _derive(pin, salt, memory, iterations);
    final blob = await crypto.wrapFamilyKeyWithSecret(key, familyKey, keyVersion);
    return jsonEncode({
      'v': 1,
      'key_version': keyVersion,
      'm': memory,
      't': iterations,
      'salt': base64.encode(salt),
      'blob': base64.encode(blob),
    });
  }

  /// The family key and its version; throws [MomenCryptoException] on a wrong PIN.
  Future<({Uint8List key, int keyVersion})> unwrap(String pin, String json) async {
    final j = jsonDecode(json) as Map<String, dynamic>;
    final version = j['key_version'] as int;
    final key = await _derive(
      pin,
      Uint8List.fromList(base64.decode(j['salt'] as String)),
      j['m'] as int? ?? defaultMemory,
      j['t'] as int? ?? defaultIterations,
    );
    final family = await crypto.unwrapFamilyKeyWithSecret(
      key,
      Uint8List.fromList(base64.decode(j['blob'] as String)),
      version,
    );
    return (key: family, keyVersion: version);
  }
}
