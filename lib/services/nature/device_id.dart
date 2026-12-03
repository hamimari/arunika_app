import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// The id sent as `X-Device-Id`.
///
/// It is a random value made on this device and kept in shared preferences. It
/// identifies the device to the abuse cap and to nothing else: it carries no
/// account, no child and nothing from the hardware, and it goes away when the
/// app is uninstalled.
class NatureDeviceId {
  static const _key = 'nature_device_id';

  final Random _random;
  String? _cached;

  NatureDeviceId({Random? random}) : _random = random ?? Random.secure();

  Future<String> value() async {
    final cached = _cached;
    if (cached != null) return cached;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    if (stored != null && stored.isNotEmpty) {
      _cached = stored;
      return stored;
    }
    final made = _generate();
    await prefs.setString(_key, made);
    _cached = made;
    return made;
  }

  String _generate() {
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final buffer = StringBuffer();
    for (var i = 0; i < 32; i++) {
      buffer.write(alphabet[_random.nextInt(alphabet.length)]);
    }
    return buffer.toString();
  }
}
