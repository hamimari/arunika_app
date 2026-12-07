import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hunt_repository.dart';
import '../data/map_store.dart';
import '../data/map_sync.dart';
import '../data/pack_cache.dart';
import '../data/play_queue.dart';
import '../data/pp_api.dart';
import '../data/pp_family.dart';
import '../data/pp_models.dart';
import '../data/share_store.dart';
import '../data/trophy_sink.dart';
import '../ui/pp_strings.dart';

class HubHunt {
  final LocalHunt local;
  final LocalMap map;

  const HubHunt(this.local, this.map);
}

class HubState {
  final bool loading;
  final PpFamily family;
  final List<LocalMap> maps;

  /// Hunts ready to play, newest map first.
  final List<HubHunt> ready;

  /// Drafts and hunts that need a pin moved.
  final List<HubHunt> unfinished;
  final List<PpTrophy> trophies;

  /// Downloaded hunts of other families.
  final List<ReceivedHunt> received;

  /// Invitations and join requests not playable yet.
  final List<PpShareGuest> waiting;
  final bool sharing;
  final String? message;

  /// The account is not known yet, so nothing on the phone may be shown.
  final bool unknownAccount;

  const HubState({
    this.loading = true,
    this.family = const PpFamily(),
    this.maps = const [],
    this.ready = const [],
    this.unfinished = const [],
    this.trophies = const [],
    this.received = const [],
    this.waiting = const [],
    this.sharing = false,
    this.message,
    this.unknownAccount = false,
  });
}

class HubCubit extends Cubit<HubState> {
  final MapStore store;
  final MapSync sync;
  final HuntRepository hunts;
  final ShareStore shares;
  final TrophySink trophies;
  final PlayQueue plays;
  final PackCache packs;
  final PpApi api;
  final PpFamilySource families;
  final bool Function() sharingEnabled;

  List<PpShareGuest> _waiting = const [];

  HubCubit({
    required this.store,
    required this.sync,
    required this.hunts,
    required this.shares,
    required this.trophies,
    required this.plays,
    required this.packs,
    required this.api,
    required this.families,
    required this.sharingEnabled,
  }) : super(const HubState());

  /// Shows what the phone has, then brings it up to date.
  Future<void> load() async {
    await _local();
    await refresh();
  }

  Future<void> _local({String? message}) async {
    final family = await families.load();
    if (!await claimPp(families, store)) {
      if (!isClosed) {
        emit(const HubState(loading: false, unknownAccount: true));
      }
      return;
    }
    // Ended access is removed on every open, with or without a network.
    await shares.purgeExpired();
    final maps = await store.all();
    final all = await hunts.list();
    final ready = <HubHunt>[], unfinished = <HubHunt>[];
    for (final map in maps) {
      for (final h in all.where((h) => h.hunt.mapId == map.id)) {
        (h.hunt.isReady ? ready : unfinished).add(HubHunt(h, map));
      }
    }
    final sharing = sharingEnabled();
    final next = HubState(
      loading: false,
      family: family,
      maps: maps,
      ready: ready,
      unfinished: unfinished,
      trophies: await trophies.list(),
      received: sharing ? await shares.all() : const [],
      waiting: sharing ? _waiting : const [],
      sharing: sharing,
      message: message,
    );
    if (!isClosed) emit(next);
  }

  Future<void> refresh() async {
    if (!await claimPp(families, store)) return _local();
    try {
      final outcome = await sync.syncAll();
      if (outcome != SyncOutcome.offline) {
        // First: ended and paused copies go even if a later step fails.
        if (sharingEnabled()) await _received();
        for (final map in await store.all()) {
          if (map.baseRev > 0) await hunts.refresh(map.id);
        }
        await plays.flush();
        await trophies.merge(await api.trophies());
        unawaited(packs.check());
      }
    } on PpApiError catch (e) {
      // The hub keeps showing the phone's copy.
      AppLogger.warning('Hub refresh: ${e.code}', name: 'PpHub');
    }
    if (isClosed) return;
    final lost = sync.lostChanges;
    sync.lostChanges = false;
    await _local(message: lost ? PpStrings.lostChanges : null);
  }

  Future<void> _received() async {
    final remote = await api.received();
    await shares.reconcile(remote);
    final stored = (await shares.ids()).toSet();
    for (final share in remote.where((s) => s.playable)) {
      if (!stored.contains(share.shareId) ||
          await shares.load(share.shareId) == null) {
        await shares.download(api, share.shareId);
      }
    }
    _waiting = [
      for (final s in remote)
        if (s.status == 'invited' ||
            s.status == 'requested' ||
            (s.status == 'approved' && s.paused))
          s,
    ];
  }

  /// Accepts a hunt a linked family sent (R5.4), behind the gate.
  Future<void> accept(
    PpShareGuest share,
    ServerParentGate gate,
    AskGate ask,
  ) async {
    try {
      await gate.run(
        ask,
        (token) => api.accept(
          share.shareId,
          'Keluarga ${state.family.nickname}',
          token,
        ),
      );
      await shares.download(api, share.shareId);
      await refresh();
    } on GateCancelled {
      // Nothing to do.
    } on PpApiError catch (e) {
      await _local(
        message: switch (e.code) {
          'OFFLINE' => PpStrings.offline,
          'LABEL_FLAGGED' || 'VALIDATION_FAILED' => PpStrings.labelFlagged,
          _ => PpStrings.generic,
        },
      );
    }
  }

  /// Deletes a map after the gate. A map the server never saw goes at once.
  Future<void> deleteMap(
    LocalMap map,
    ServerParentGate gate,
    AskGate ask,
  ) async {
    try {
      await gate.run(ask, (token) async {
        if (map.baseRev > 0) await api.deleteMap(map.id, token);
      });
      for (final h in await hunts.list(mapId: map.id)) {
        await hunts.remove(h.hunt.id);
      }
      await store.remove(map.id);
      await _local();
    } on GateCancelled {
      // Nothing to do.
    } on PpApiError catch (e) {
      await _local(message: e.offline ? PpStrings.offline : PpStrings.generic);
    }
  }
}
