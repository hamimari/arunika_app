import 'dart:io';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pack_cache.dart';
import 'pp_db.dart';
import 'pp_family.dart';
import 'pp_files.dart';
import 'share_store.dart';

/// After account deletion: drawings, hunts, play states, received hunts, voice
/// files, downloaded packs and the share key leave the phone.
Future<void> wipePpData({Future<Directory> Function()? mediaRoot}) async {
  Future<void> step(String name, Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      AppLogger.warning('Peta data not removed: $name', name: 'Pp', error: e);
    }
  }

  if (!locator.isRegistered<PpDb>()) return;
  locator<ServerParentGate>().invalidate();
  await step('received', () => locator<ShareStore>().wipe());
  await step('media', () async {
    final dir = await (mediaRoot ?? ppMediaRoot)();
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  await step('packs', () => locator<PackCache>().wipe());
  await step('database', () => locator<PpDb>().destroy());
  await step('settings', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(PpFamilySource.parentLabelKey);
  });
}

/// On logout: received hunts go; the family's own drawings stay for the same
/// account signing in again (another account wipes them, see MapStore.claim).
Future<void> clearPpSession(ServerParentGate gate, ShareStore shares) async {
  gate.invalidate();
  try {
    await shares.purgeAll();
  } catch (e) {
    AppLogger.warning('Received hunts not removed', name: 'Pp', error: e);
  }
}
