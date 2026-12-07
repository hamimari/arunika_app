import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:flutter/widgets.dart';

import '../domain/map_doc.dart';
import '../domain/map_merge.dart';
import 'map_store.dart';
import 'pp_api.dart';
import 'pp_models.dart';

enum SyncOutcome {
  synced,
  offline,

  /// Still dirty: a second conflict, or the server refused it for now.
  pending,

  /// The server refused the map for the free limit or a Premium template.
  premiumRequired,

  /// Deleted on another phone.
  removed,
}

/// Local-first sync of drawings (R2.8, design D-MERGE).
class MapSync with WidgetsBindingObserver {
  final MapStore store;
  final PpApi api;
  final bool Function() enabled;

  /// The signed-in account, claimed before anything is sent or received.
  final Future<String?> Function()? account;

  static const saveDelay = Duration(milliseconds: 500);
  static const syncDelay = Duration(seconds: 2);

  Timer? _saveTimer;
  Timer? _syncTimer;
  MapDoc? _unsaved;
  Future<void> _saving = Future.value();

  /// Called after a merge so an open editor can show the merged drawing.
  final _changes = StreamController<String>.broadcast();

  MapSync({
    required this.store,
    required this.api,
    required this.enabled,
    this.account,
  });

  /// Autosave of an edit (R2.8): written to the phone within a second, sent
  /// two seconds after the last edit.
  void edited(MapDoc doc) {
    if (_unsaved != null && _unsaved!.mapId != doc.mapId) {
      unawaited(flush());
    }
    _unsaved = doc;
    // Not restarted by later edits, so non-stop drawing is still saved.
    _saveTimer ??= Timer(saveDelay, () => unawaited(flush()));
    _syncTimer?.cancel();
    _syncTimer = Timer(syncDelay, () async {
      await flush();
      await syncMap(doc.mapId);
    });
  }

  /// Writes the waiting edit now.
  Future<void> flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final doc = _unsaved;
    _unsaved = null;
    if (doc == null) return _saving;
    return _saving = _saving.then((_) => store.saveLocal(doc));
  }

  Stream<String> get changes => _changes.stream;

  /// Set when a merge had to drop some of this phone's edit.
  bool lostChanges = false;

  Future<void> _queue = Future.value();

  /// Runs sync work one at a time, so two triggers cannot race a revision.
  Future<T> _serial<T>(Future<T> Function() work) {
    final done = _queue.then((_) => work());
    _queue = done.then((_) {}, onError: (_) {});
    return done;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(syncAll());
  }

  Future<SyncOutcome> syncMap(String id) => _serial(() => _push(id));

  Future<SyncOutcome> syncAll() => _serial(_syncAll);

  Future<bool> _claim() async {
    if (account == null) return true;
    final id = await account!();
    if (id == null) return false;
    await store.claim(id);
    return true;
  }

  Future<SyncOutcome> _syncAll() async {
    if (!enabled() || !await _claim()) return SyncOutcome.pending;
    try {
      final remote = await api.maps();
      for (final id in remote.deleted) {
        if (await store.get(id) != null) {
          await store.remove(id);
          _changes.add(id);
        }
      }
      for (final summary in remote.maps) {
        await _pull(summary);
      }
    } on PpApiError catch (e) {
      if (e.offline) return SyncOutcome.offline;
      AppLogger.warning('Map list failed: ${e.code}', name: 'PpSync');
      return SyncOutcome.pending;
    }
    var outcome = SyncOutcome.synced;
    for (final map in await store.all()) {
      if (!map.dirty) continue;
      final one = await _push(map.id);
      if (one != SyncOutcome.synced && one != SyncOutcome.removed) {
        outcome = one;
      }
    }
    return outcome;
  }

  Future<void> _pull(PpMapSummary summary) async {
    final local = await store.get(summary.id);
    if (local != null && summary.rev <= local.baseRev) return;
    try {
      final server = await api.getMap(summary.id);
      if (local == null || !local.dirty) {
        await store.saveSynced(
          server.id,
          doc: server.doc,
          base: server.doc,
          rev: server.rev,
          dirty: false,
        );
      } else {
        await _merge(local, server.doc, server.rev);
      }
      _changes.add(server.id);
    } on PpApiError catch (e) {
      if (e.offline) rethrow;
    } on FormatException {
      AppLogger.warning('Unreadable map from server', name: 'PpSync');
    }
  }

  Future<LocalMap> _merge(LocalMap local, MapDoc server, int rev) async {
    final result = mergeDocs(local.base ?? _empty(server), local.doc, server);
    if (result.lostLocal) lostChanges = true;
    await store.saveSynced(
      local.id,
      doc: result.doc,
      base: server,
      rev: rev,
      dirty: !sameContent(result.doc, server),
    );
    return (await store.get(local.id))!;
  }

  /// A base with nothing in it, for a map this phone never saw acknowledged.
  static MapDoc _empty(MapDoc like) => like.copyWith(
    layers: [
      for (final l in like.layers) MapLayer(id: l.id, base: l.base),
    ],
    doors: const [],
  );

  /// Sends one dirty map: create when new, else save with the base revision,
  /// merging and retrying once on a conflict.
  Future<SyncOutcome> _push(String id) async {
    if (!enabled() || !await _claim()) return SyncOutcome.pending;
    var map = await store.get(id);
    if (map == null || !map.dirty) return SyncOutcome.synced;
    try {
      if (map.baseRev == 0) {
        final sent = map.doc;
        final server = await api.createMap(
          id: id,
          templateId: sent.template,
          name: sent.name,
          childId: await store.childOf(id),
          doc: sent,
        );
        await _acknowledge(id, sent, server.rev);
        // An id already on the server keeps its own drawing: merge into it.
        if (!sameContent(server.doc, sent)) {
          await _merge((await store.get(id))!, server.doc, server.rev);
          _changes.add(id);
        }
        return SyncOutcome.synced;
      }
      for (var attempt = 0; attempt < 2; attempt++) {
        final sent = map!.doc;
        try {
          final rev = await api.saveMap(id, map.baseRev, sent);
          await _acknowledge(id, sent, rev);
          return SyncOutcome.synced;
        } on PpApiError catch (e) {
          if (e.code != 'REV_CONFLICT') rethrow;
          final server = asJson(e.data['server']);
          map = await _merge(
            map,
            MapDoc.fromJson(asJson(server['doc'])),
            (server['rev'] as num).toInt(),
          );
          _changes.add(id);
          if (!map.dirty) return SyncOutcome.synced;
        }
      }
      return SyncOutcome.pending;
    } on PpApiError catch (e) {
      if (e.offline) return SyncOutcome.offline;
      if (e.code == 'MAP_NOT_FOUND') {
        await store.remove(id);
        _changes.add(id);
        return SyncOutcome.removed;
      }
      if (e.code == 'PREMIUM_REQUIRED') return SyncOutcome.premiumRequired;
      AppLogger.warning('Map save refused: ${e.code}', name: 'PpSync');
      return SyncOutcome.pending;
    } on FormatException {
      AppLogger.warning('Unreadable conflict copy', name: 'PpSync');
      return SyncOutcome.pending;
    }
  }

  /// [sent] is on the server as [rev]; edits made meanwhile stay dirty.
  Future<void> _acknowledge(String id, MapDoc sent, int rev) async {
    final now = await store.get(id);
    if (now == null) return;
    await store.saveSynced(
      id,
      doc: now.doc,
      base: sent,
      rev: rev,
      dirty: !sameContent(now.doc, sent),
    );
  }

  void dispose() {
    _saveTimer?.cancel();
    _syncTimer?.cancel();
    _changes.close();
  }
}
