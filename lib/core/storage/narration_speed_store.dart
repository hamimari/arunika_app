import 'package:shared_preferences/shared_preferences.dart';

/// How fast a dongeng is read out, in the order the reader's button cycles.
enum NarrationSpeed {
  normal('Normal', 1.0),
  sedang('Sedang', 0.9),
  pelan('Pelan', 0.75);

  const NarrationSpeed(this.label, this.rate);

  final String label;

  /// Playback rate of the recording; 1 is as it was made.
  final double rate;

  NarrationSpeed get next => values[(index + 1) % values.length];
}

/// Remembers the level on this device, for every dongeng.
class NarrationSpeedStore {
  NarrationSpeedStore._();

  static const _key = 'dongeng_narration_speed';

  static Future<NarrationSpeed> load() async {
    final prefs = await SharedPreferences.getInstance();
    return NarrationSpeed.values.asNameMap()[prefs.getString(_key)] ??
        NarrationSpeed.sedang;
  }

  static Future<void> save(NarrationSpeed speed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, speed.name);
  }
}
