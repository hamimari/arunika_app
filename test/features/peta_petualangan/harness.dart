import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_api.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_media_io.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:arunika_app/features/peta_petualangan/pp_di.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'ui_fakes.dart';

class _Flags extends FeatureFlagApi {
  final bool on;
  final bool sharing;

  _Flags(this.on, this.sharing);

  @override
  Future<Map<String, dynamic>> fetchFlags() async => {
    'peta_petualangan': on,
    'pp_sharing': sharing,
  };
}

/// The real feature registrations with the device and the network replaced.
class PpHarness {
  final PpDb db;
  final FakeServer server;
  final FakeFamilies families;
  final FakePacks packs;
  final FakeTts tts = FakeTts();
  final FakeAudio audio = FakeAudio();
  final FakeRecorder recorder = FakeRecorder();
  final FakeGateApi gateApi = FakeGateApi();
  final MemorySecrets secrets = MemorySecrets();
  final Directory media = tempDir();

  PpHarness(this.db, this.server, this.families, this.packs);

  MapStore get maps => locator<MapStore>();
  HuntRepository get hunts => locator<HuntRepository>();
  ShareStore get shares => locator<ShareStore>();

  /// A map the server already has.
  Future<MapDoc> addMap([String template = 'rumah_halaman']) async {
    final doc = templateDoc(template, name: 'Rumah Hamiz');
    await maps.saveSynced(
      doc.mapId,
      doc: doc,
      base: doc,
      rev: 1,
      dirty: false,
    );
    return doc;
  }
}

/// google_fonts looks fonts up in the asset manifest and fails the test when
/// they are not bundled. Widget tests here do real asynchronous work, which
/// lets that failure surface, so the manifest is simply never answered and
/// the default font is used. Other assets are read from the project.
void holdFontLoading() {
  // A cached asset future from an earlier test never completes in this one.
  rootBundle.clear();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) {
        final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List()));
        if (key.startsWith('AssetManifest')) {
          return Completer<ByteData?>().future;
        }
        final file = File(key);
        return Future.value(
          file.existsSync()
              ? ByteData.sublistView(file.readAsBytesSync())
              : null,
        );
      });
}

Future<PpHarness> ppHarness(
  WidgetTester tester, {
  FakeServer? server,
  bool premium = false,
  bool enabled = true,
  bool sharing = true,
  bool gatePassed = true,
  Size size = const Size(420, 900),
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  holdFontLoading();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  late PpHarness h;
  await tester.runAsync(() async {
    await locator.reset();
    final flags = FeatureFlagsNotifier(_Flags(enabled, sharing));
    await flags.refresh();
    final db = memoryDb();
    h = PpHarness(
      db,
      server ?? FakeServer(),
      FakeFamilies(premium ? premiumFamily : freeFamily),
      FakePacks(db),
    );
    locator.registerSingleton<FeatureFlagsNotifier>(flags);
    registerPp(locator);
    for (final unregister in <Future<void> Function()>[
      () async => await locator.unregister<PpDb>(),
      () async => await locator.unregister<PpApi>(),
      () async => await locator.unregister<PackCache>(),
      () async => await locator.unregister<PpFamilySource>(),
      () async => await locator.unregister<ServerParentGate>(),
      () async => await locator.unregister<HuntRepository>(),
      () async => await locator.unregister<ShareStore>(),
      () async => await locator.unregister<PpTts>(),
      () async => await locator.unregister<PpAudio>(),
      () async => await locator.unregister<PpRecorder>(),
    ]) {
      await unregister();
    }
    final gate = ServerParentGate(h.gateApi);
    if (gatePassed) {
      final token = await h.gateApi.verify('c', 1);
      gate.remember(token);
    }
    locator
      ..registerSingleton<PpDb>(db)
      ..registerSingleton<PpApi>(h.server.api())
      ..registerSingleton<PackCache>(h.packs)
      ..registerSingleton<PpFamilySource>(h.families)
      ..registerSingleton<ServerParentGate>(gate)
      ..registerSingleton(
        HuntRepository(
          api: locator(),
          db: db,
          gate: gate,
          mediaRoot: () async => h.media,
        ),
      )
      ..registerSingleton(
        ShareStore(
          db: db,
          secrets: h.secrets,
          mediaRoot: () async => h.media,
        ),
      )
      ..registerSingleton<PpTts>(h.tts)
      ..registerFactory<PpAudio>(() => h.audio)
      ..registerFactory<PpRecorder>(() => h.recorder);
  });
  addTearDown(() async {
    await locator.reset();
    if (h.media.existsSync()) h.media.deleteSync(recursive: true);
  });
  return h;
}

/// Lets database, file and fake network work finish, then draws it. Screens
/// with spinners never "settle", so this pumps a fixed number of frames.
Future<void> settle(WidgetTester tester, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 4)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// Shows [page] with a router that knows `/premium`, as the app does.
Future<void> pumpPp(WidgetTester tester, Widget page) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/premium',
        builder: (_, _) => const Scaffold(body: Text('HALAMAN PREMIUM')),
      ),
    ],
  );
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await settle(tester);
}

/// Closes the screens and lets autosave and banner timers run out.
Future<void> finishPp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 2));
  await settle(tester, 4);
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Taps a grid cell of the map on screen.
Future<void> tapMapCell(
  WidgetTester tester,
  int x,
  int y, {
  int cols = 14,
}) async {
  final map = find.byKey(const ValueKey('pp-map'));
  await tester.ensureVisible(map);
  await tester.pump();
  final rect = tester.getRect(map);
  final cell = rect.width / cols;
  await tester.tapAt(rect.topLeft + Offset((x + 0.5) * cell, (y + 0.5) * cell));
  await settle(tester);
}
