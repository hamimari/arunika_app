import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// After account deletion: the Momen database, media folder, secure-storage
/// keys and Drive sign-in leave the phone. The Drive folder itself stays.
Future<void> wipeMomenData() async {
  try {
    locator<MomenSyncController>().stop();
    await locator<MomenRepository>().destroy(
      mediaRoot: await locator<MomenMediaStore>().momenRoot(),
    );
    await locator<MomenKeyring>().wipe();
    await locator<DriveAuth>().disconnect();
    final prefs = await SharedPreferences.getInstance();
    for (final k in ['momen_content_v1', 'momen_events_queue', 'momen_wifi_only', 'momen_drive_email', 'momen_view']) {
      await prefs.remove(k);
    }
  } catch (e) {
    AppLogger.warning('Momen data not removed', name: 'Momen', error: e);
  }
}
