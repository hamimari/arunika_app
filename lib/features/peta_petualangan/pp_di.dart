import 'dart:async';

import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/parent_gate/parent_gate_api.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import 'bloc/hub_cubit.dart';
import 'bloc/hunt_editor_cubit.dart';
import 'bloc/join_cubit.dart';
import 'bloc/map_editor_cubit.dart';
import 'bloc/play_cubit.dart';
import 'bloc/share_cubit.dart';
import 'data/hunt_repository.dart';
import 'data/map_store.dart';
import 'data/map_sync.dart';
import 'data/pack_cache.dart';
import 'data/play_queue.dart';
import 'data/pp_api.dart';
import 'data/pp_db.dart';
import 'data/pp_family.dart';
import 'data/pp_media_io.dart';
import 'data/pp_wipe.dart';
import 'data/share_store.dart';
import 'data/trophy_sink.dart';
import 'domain/clue_filter.dart';
import 'pp_args.dart';

export 'pp_args.dart';

/// Logout removes received hunts. Called as soon as the sign-in state is
/// known, without waiting for the network; a start while signed out also
/// removes what a logout that was cut short left behind.
void watchPpSession(GetIt locator) {
  final auth = locator<AuthNotifier>();
  void check() {
    if (!auth.isLoggedIn) {
      unawaited(clearPpSession(locator(), locator()));
    }
  }

  auth.addListener(check);
  check();
}

/// Run once the flags are known: drawings sync on start and resume, the pack
/// is checked and queued plays are sent. Nothing is requested while the flag
/// is off.
void startPp(GetIt locator) {
  final auth = locator<AuthNotifier>();
  WidgetsBinding.instance.addObserver(locator<MapSync>());
  // Also fills the look-alike table that room names are checked with.
  unawaited(ClueFilter.load());
  if (!auth.isLoggedIn ||
      !locator<FeatureFlagsNotifier>().petaPetualanganEnabled) {
    return;
  }
  unawaited(
    locator<MapSync>().syncAll().then((_) => locator<PlayQueue>().flush()),
  );
  unawaited(locator<PackCache>().check());
}

/// Everything Peta Petualangan needs, called from `setupLocator`.
void registerPp(GetIt locator) {
  locator
    ..registerLazySingleton(() => ServerParentGate(ParentGateApi()))
    ..registerLazySingleton(PpDb.new)
    ..registerLazySingleton(PpApi.new)
    ..registerLazySingleton(
      () => MapStore(
        locator(),
        // Another account's recordings do not stay behind.
        onOwnerChange: () async {
          final hunts = locator<HuntRepository>();
          final dir = await hunts.mediaRoot();
          if (await dir.exists()) await dir.delete(recursive: true);
          hunts.changes.value++;
        },
        onRemoveHunt: (id) => locator<HuntRepository>().remove(id),
      ),
    )
    ..registerLazySingleton(PpFamilySource.new)
    ..registerLazySingleton(
      () => MapSync(
        store: locator(),
        api: locator(),
        enabled: () => locator<FeatureFlagsNotifier>().petaPetualanganEnabled,
        account: () async => (await locator<PpFamilySource>().load()).accountId,
      ),
    )
    ..registerLazySingleton(() => PackCache(api: locator(), db: locator()))
    ..registerLazySingleton(
      () => HuntRepository(api: locator(), db: locator(), gate: locator()),
    )
    ..registerLazySingleton(() => ShareStore(db: locator()))
    ..registerLazySingleton<TrophySink>(() => LocalTrophySink(locator()))
    ..registerLazySingleton(
      () => PlayQueue(
        db: locator(),
        api: locator(),
        trophies: locator(),
        claim: () => claimPp(locator(), locator()),
        purgeShare: (id) => locator<ShareStore>().purge(id),
      ),
    )
    ..registerLazySingleton<PpTts>(DevicePpTts.new)
    ..registerFactory<PpAudio>(JustPpAudio.new)
    ..registerFactory<PpRecorder>(DevicePpRecorder.new)
    ..registerFactory(
      () => HubCubit(
        store: locator(),
        sync: locator(),
        hunts: locator(),
        shares: locator(),
        trophies: locator(),
        plays: locator(),
        packs: locator(),
        api: locator(),
        families: locator(),
        sharingEnabled: () => locator<FeatureFlagsNotifier>().ppSharingEnabled,
      ),
    )
    ..registerFactoryParam<MapEditorCubit, String, void>(
      (mapId, _) => MapEditorCubit(
        mapId: mapId,
        store: locator(),
        sync: locator(),
        packs: locator(),
        families: locator(),
        tts: locator(),
      ),
    )
    ..registerFactoryParam<HuntEditorCubit, HuntEditorArgs, void>(
      (args, _) => HuntEditorCubit(
        mapId: args.mapId,
        huntId: args.huntId,
        roleSwap: args.roleSwap,
        store: locator(),
        sync: locator(),
        hunts: locator(),
        packs: locator(),
        api: locator(),
        families: locator(),
        gate: locator(),
        recorder: locator(),
        audio: locator(),
        tts: locator(),
      ),
    )
    ..registerFactoryParam<PlayCubit, PlayArgs, void>(
      (args, _) => PlayCubit(
        source: (family) => args.shareId != null
            ? loadReceivedHunt(
                args.shareId!,
                shares: locator(),
                packs: locator(),
                childId: family.childId,
              )
            : loadOwnHunt(
                args.huntId!,
                hunts: locator(),
                maps: locator(),
                packs: locator(),
                childId: family.childId,
              ),
        db: locator(),
        plays: locator(),
        trophies: locator(),
        families: locator(),
        audio: locator(),
        tts: locator(),
      ),
    )
    ..registerFactoryParam<ShareCubit, String, void>(
      (huntId, _) => ShareCubit(
        huntId: huntId,
        api: locator(),
        hunts: locator(),
        families: locator(),
        gate: locator(),
        shares: locator(),
      ),
    )
    ..registerFactory(
      () => JoinCubit(
        api: locator(),
        shares: locator(),
        families: locator(),
        gate: locator(),
      ),
    );
}
