
import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';

class RecoveryCodeException implements Exception {
  const RecoveryCodeException();

  @override
  String toString() => 'Kode pemulihan tidak cocok';
}

/// 24 BIP39 English words for 256 bits of entropy plus an 8-bit checksum.
class RecoveryCode {
  static const asset = 'assets/momen/bip39_english.txt';
  static const _info = 'arunika-momen-recovery-v1';

  final List<String> wordList;

  RecoveryCode(this.wordList) {
    assert(wordList.length == 2048);
  }

  static Future<RecoveryCode> load() async => RecoveryCode(
    (await rootBundle.loadString(asset)).split('\n').map((w) => w.trim()).where((w) => w.isNotEmpty).toList(),
  );

  Uint8List newEntropy() => Uint8List.fromList(SecretKeyData.random(length: 32).bytes);

  List<String> encode(Uint8List entropy) {
    assert(entropy.length == 32);
    final check = sha256.convert(entropy).bytes.first;
    final bits = StringBuffer();
    for (final b in [...entropy, check]) {
      bits.write(b.toRadixString(2).padLeft(8, '0'));
    }
    final s = bits.toString();
    return [
      for (var i = 0; i < 24; i++)
        wordList[int.parse(s.substring(i * 11, i * 11 + 11), radix: 2)],
    ];
  }

  /// Entropy and its words.
  (Uint8List, List<String>) generate() {
    final e = newEntropy();
    return (e, encode(e));
  }

  Uint8List parse(String input) {
    final words = input
        .toLowerCase()
        .split(RegExp(r'[\s,]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length != 24) throw const RecoveryCodeException();
    final bits = StringBuffer();
    for (final w in words) {
      final i = wordList.indexOf(w);
      if (i < 0) throw const RecoveryCodeException();
      bits.write(i.toRadixString(2).padLeft(11, '0'));
    }
    final s = bits.toString();
    final bytes = <int>[
      for (var i = 0; i < 33; i++) int.parse(s.substring(i * 8, i * 8 + 8), radix: 2),
    ];
    final entropy = Uint8List.fromList(bytes.sublist(0, 32));
    if (sha256.convert(entropy).bytes.first != bytes[32]) {
      throw const RecoveryCodeException();
    }
    return entropy;
  }

  /// The wrapping secret derived from the entropy (HKDF-SHA256).
  static Future<Uint8List> secretKey(Uint8List entropy) async {
    final k = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
      secretKey: SecretKey(entropy),
      nonce: const [],
      info: _info.codeUnits,
    );
    return Uint8List.fromList(await k.extractBytes());
  }
}
