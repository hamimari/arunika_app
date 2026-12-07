import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_media_io.dart';

import 'fakes.dart';

const premiumFamily = PpFamily(
  accountId: 'acc-1',
  childId: 'child-1',
  nickname: 'Hamiz',
  premium: true,
  childAge: 5,
);

const freeFamily = PpFamily(
  accountId: 'acc-1',
  childId: 'child-1',
  nickname: 'Hamiz',
  childAge: 5,
);

class FakeFamilies extends PpFamilySource {
  PpFamily family;

  FakeFamilies([this.family = freeFamily]) : super(profile: () async => null);

  @override
  Future<PpFamily> load() async => family;

  @override
  Future<void> setParentLabel(String label) async {
    family = PpFamily(
      accountId: family.accountId,
      childId: family.childId,
      nickname: family.nickname,
      parentLabel: label,
      premium: family.premium,
      childAge: family.childAge,
    );
  }
}

/// The bundled pack without touching the disk.
class FakePacks extends PackCache {
  FakePacks(PpDb db, {PpPack? pack})
    : pack = pack ?? bundledPack(),
      super(
        api: FakeServer().api(),
        db: db,
        root: () async => Directory.systemTemp,
      );

  final PpPack pack;
  int checks = 0;

  @override
  Future<PpPack> current() async => pack;

  @override
  Future<bool> check({bool force = false, bool needed = false}) async {
    checks++;
    return false;
  }

  @override
  Future<void> wipe() async {}
}

class FakeTts implements PpTts {
  FakeTts({this.voice = true});

  final bool voice;
  final spoken = <String>[];

  @override
  Future<bool> available() async => voice;

  @override
  Future<void> speak(String text) async {
    if (voice) spoken.add(text);
  }

  @override
  Future<void> stop() async {}
}

class FakeAudio implements PpAudio {
  final played = <String>[];

  @override
  Future<void> playFile(String path) async => played.add('file:$path');

  @override
  Future<void> playBytes(Uint8List bytes) async =>
      played.add('bytes:${bytes.length}');

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class FakeRecorder implements PpRecorder {
  bool allowed = true;
  int starts = 0;
  int stops = 0;
  int cancels = 0;

  @override
  Future<bool> start() async {
    if (!allowed) return false;
    starts++;
    return true;
  }

  @override
  Future<Uint8List?> stop() async {
    stops++;
    return Uint8List.fromList([0xFF, 0xF1, 1, 2, 3]);
  }

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> dispose() async {}
}

/// A map store and a sync that never sends, for editor tests.
({MapStore store, MapSync sync}) localMaps(PpDb db) {
  final store = MapStore(db);
  return (
    store: store,
    sync: MapSync(store: store, api: FakeServer().api(), enabled: () => false),
  );
}

final seeded = Random(7);
