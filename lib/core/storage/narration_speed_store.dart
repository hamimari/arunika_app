import 'package:shared_preferences/shared_preferences.dart';

/// How fast a dongeng is read out, in the order the reader shows the choices.
enum NarrationSpeed {
  pelan('Pelan', '0,75×', 0.75, 'ic_speed_1_kura_kura_pelan'),
  biasa('Biasa', '1×', 1.0, 'ic_speed_2_jalan_biasa'),
  cepat('Cepat', '1,25×', 1.25, 'ic_speed_3_kelinci_cepat');

  const NarrationSpeed(this.title, this.label, this.rate, this._icon);

  /// Said by a screen reader.
  final String title;

  /// Shown under the icon.
  final String label;

  /// Playback rate of the recording; 1 is as it was made.
  final double rate;

  final String _icon;

  String icon({required bool selected}) =>
      'assets/icons/speed/$_icon${selected ? '_aktif' : ''}.svg';
}

/// Remembers the level on this device, for every dongeng.
class NarrationSpeedStore {
  NarrationSpeedStore._();

  static const _key = 'dongeng_narration_speed';

  static Future<NarrationSpeed> load() async {
    final prefs = await SharedPreferences.getInstance();
    return NarrationSpeed.values.asNameMap()[prefs.getString(_key)] ??
        NarrationSpeed.biasa;
  }

  static Future<void> save(NarrationSpeed speed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, speed.name);
  }
}
