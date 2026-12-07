import 'dart:io';

import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_wipe.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'ready_hunt.dart';

class _Packs extends PackCache {
  _Packs(PpDb db, Directory dir)
    : super(api: FakeServer().api(), db: db, root: () async => dir);
  bool wiped = false;

  @override
  Future<void> wipe() async {
    wiped = true;
    await super.wipe();
  }
}

void main() {
  late PpDb db;
  late Directory media;
  late Directory packDir;
  late MemorySecrets secrets;
  late ShareStore shares;
  late _Packs packs;
  late ServerParentGate gate;

  setUp(() async {
    await locator.reset();
    SharedPreferences.setMockInitialValues({
      PpFamilySource.parentLabelKey: 'Ibu',
    });
    db = memoryDb();
    media = tempDir();
    packDir = tempDir();
    secrets = MemorySecrets();
    shares = ShareStore(
      db: db,
      secrets: secrets,
      mediaRoot: () async => media,
    );
    packs = _Packs(db, packDir);
    gate = openGate();
    locator
      ..registerSingleton<PpDb>(db)
      ..registerSingleton<ShareStore>(shares)
      ..registerSingleton<PackCache>(packs)
      ..registerSingleton<ServerParentGate>(gate);

    await MapStore(db).create(templateDoc('halaman'));
    await shares.save(
      shareId,
      DateTime.utc(2099),
      snapshotOf(readyHunt()),
    );
    File('${media.path}/$huntId/voice.aac')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2]);
    File('${packDir.path}/v5/manifest.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
  });

  tearDown(() async {
    await locator.reset();
    await db.close();
    for (final d in [media, packDir]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  test('account deletion removes everything of Peta Petualangan', () async {
    await wipePpData(mediaRoot: () async => media);

    expect(await MapStore(db).all(), isEmpty);
    expect(await shares.ids(), isEmpty);
    expect(secrets.values, isEmpty);
    expect(media.existsSync(), isFalse);
    expect(packDir.existsSync(), isFalse);
    expect(packs.wiped, isTrue);
    expect(gate.cachedToken, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PpFamilySource.parentLabelKey), isNull);
  });

  test('one failing step does not stop the others', () async {
    await wipePpData(mediaRoot: () async => throw const FileSystemException());
    expect(await MapStore(db).all(), isEmpty);
    expect(secrets.values, isEmpty);
  });

  test('logout drops received hunts and keeps the family drawings', () async {
    await clearPpSession(gate, shares);
    expect(await shares.ids(), isEmpty);
    expect(Directory('${media.path}/received').existsSync(), isFalse);
    expect(await MapStore(db).all(), hasLength(1));
    expect(gate.cachedToken, isNull);
  });

  test('does nothing when the feature was never wired', () async {
    await locator.reset();
    await wipePpData(mediaRoot: () async => media);
    expect(media.existsSync(), isTrue);
  });
}
