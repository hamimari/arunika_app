import 'package:arunika_app/core/utils/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// This install's random id (also the Momen device id), created on first use.
Future<String> installId() async {
  final prefs = await SharedPreferences.getInstance();
  var id = prefs.getString('report_device_id');
  if (id == null) {
    id = uuidV4();
    await prefs.setString('report_device_id', id);
  }
  return id;
}
