import 'dart:convert';
import 'dart:typed_data';

import 'package:arunika_app/core/utils/install_id.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secrets of this install: device key pair, family keys, author label.
class MomenKeyring {
  static const _skKey = 'momen_device_sk_v1';
  static const _familyKeys = 'momen_family_keys_v1';
  static const _authorKey = 'momen_author_label';
  static const _letterPrefix = 'momen_letter_';

  final FlutterSecureStorage _storage;
  final MomenCrypto _crypto;
  final Future<String> Function() _deviceId;

  MomenKeyring(
    this._crypto, {
    FlutterSecureStorage? storage,
    Future<String> Function()? deviceId,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _deviceId = deviceId ?? installId;

  DeviceKeyPair? _pair;
  Map<int, Uint8List>? _keys;

  Future<String> deviceId() => _deviceId();

  /// Generated once.
  Future<DeviceKeyPair> deviceKeyPair() async {
    if (_pair != null) return _pair!;
    final raw = await _storage.read(key: _skKey);
    if (raw != null) {
      return _pair = await _crypto.deviceKeyPairFromSeed(
        Uint8List.fromList(base64.decode(raw)),
      );
    }
    final pair = await _crypto.newDeviceKeyPair();
    await _storage.write(key: _skKey, value: base64.encode(pair.seed));
    return _pair = pair;
  }

  Future<AuthorLabel?> authorLabel() async =>
      authorFrom(await _storage.read(key: _authorKey));

  Future<void> setAuthorLabel(AuthorLabel label) =>
      _storage.write(key: _authorKey, value: label.name);

  Future<Map<int, Uint8List>> _load() async {
    if (_keys != null) return _keys!;
    final raw = await _storage.read(key: _familyKeys);
    final out = <int, Uint8List>{};
    if (raw != null) {
      for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) {
        out[int.parse(e.key)] = Uint8List.fromList(base64.decode(e.value as String));
      }
    }
    return _keys = out;
  }

  Future<void> putFamilyKey(int version, Uint8List key) async {
    final keys = await _load();
    keys[version] = key;
    await _storage.write(
      key: _familyKeys,
      value: jsonEncode({for (final e in keys.entries) '${e.key}': base64.encode(e.value)}),
    );
  }

  Future<bool> hasKeys() async => (await _load()).isNotEmpty;

  Future<int?> currentVersion() async {
    final k = await _load();
    return k.isEmpty ? null : (k.keys.toList()..sort()).last;
  }

  Future<Uint8List?> keyFor(int version) async => (await _load())[version];

  Future<void> putLetterKey(String recordId, Uint8List key) =>
      _storage.write(key: '$_letterPrefix$recordId', value: base64.encode(key));

  Future<Uint8List?> letterKey(String recordId) async {
    final raw = await _storage.read(key: '$_letterPrefix$recordId');
    return raw == null ? null : Uint8List.fromList(base64.decode(raw));
  }

  /// Account deletion: forget everything Momen keeps in secure storage.
  Future<void> wipe() async {
    final all = await _storage.readAll();
    for (final k in all.keys) {
      if (k == _skKey || k == _familyKeys || k == _authorKey || k.startsWith(_letterPrefix)) {
        await _storage.delete(key: k);
      }
    }
    _pair = null;
    _keys = null;
  }
}
