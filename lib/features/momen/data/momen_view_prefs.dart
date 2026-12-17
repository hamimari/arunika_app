import 'package:shared_preferences/shared_preferences.dart';

enum MomenView { map, timeline }

/// Which view the Momen tab opens on: the map until the parent picks another.
abstract final class MomenViewPrefs {
  static const key = 'momen_view';

  static Future<MomenView> load() async =>
      (await SharedPreferences.getInstance()).getString(key) == MomenView.timeline.name ? MomenView.timeline : MomenView.map;

  static Future<void> save(MomenView view) async => (await SharedPreferences.getInstance()).setString(key, view.name);
}
