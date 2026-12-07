import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/hub_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/play_queue.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_api.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_family.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:arunika_app/features/peta_petualangan/pp_di.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_belajar_menu.dart';
import 'fakes.dart';
import 'harness.dart';
import 'play_setup.dart';
import 'ready_hunt.dart';

class _Auth extends AuthNotifier {
  bool signedIn = true;

  @override
  bool get isLoggedIn => signedIn;

  void signOut() {
    signedIn = false;
    notifyListeners();
  }
}

/// An API whose media downloads wait for [until].
class _Held extends PpApi {
  final Future<void> until;

  _Held(FakeServer server, this.until)
    : super(dio: server.dio(), plain: server.dio(), baseUrl: apiBase);

  @override
  Future<Uint8List> download(String url, {int max = 1024}) async {
    await until;
    return super.download(url, max: max);
  }
}

/// Secure storage that answers late, as the platform channel does.
class _SlowSecrets extends MemorySecrets {
  @override
  Future<String?> read(String key) async {
    final value = values[key];
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return value;
  }
}

const _other = PpFamily(accountId: 'acc-2', nickname: 'Nadia');

Reply _quiet(Call c) {
  if (c.path == '/pp/maps') return const Reply(200, {'data': <Object>[]});
  if (c.path == '/pp/trophies') return Reply.data(<Object>[]);
  if (c.path == '/pp/shares/received') return Reply.data(<Object>[]);
  if (c.path.endsWith('/hunts')) return Reply.data(<Object>[]);
  return Reply.data(<String, Object>{});
}

void main() {
  group('another account', () {
    testWidgets('sees nothing while its account id is still unknown', (
      tester,
    ) async {
      final h = await ppHarness(tester, server: FakeServer(_quiet));
      await tester.runAsync(() async {
        await h.maps.claim('acc-1');
        await h.addMap();
        await h.hunts.put(readyHunt());
        // Signed in as someone else, profile not cached yet.
        h.families.family = const PpFamily();
        final hub = locator<HubCubit>();
        await hub.load();
        expect(hub.state.maps, isEmpty);
        expect(hub.state.ready, isEmpty);
        expect(h.server.calls, isEmpty);
        await hub.close();
      });
    });

    testWidgets('does not send the queued plays of the one before', (
      tester,
    ) async {
      final h = await ppHarness(tester, server: FakeServer(_quiet));
      await tester.runAsync(() async {
        await h.maps.claim('acc-1');
        await locator<PlayQueue>().start(
          huntId: huntId,
          playId: uuid(5),
          at: DateTime.utc(2026, 12, 8),
        );
        h.families.family = _other;
        await locator<PlayQueue>().flush();
        expect(h.server.calls, isEmpty);
        expect(await locator<PlayQueue>().pending(), isEmpty);
      });
    });

    testWidgets('is not told how many hunts the one before had', (
      tester,
    ) async {
      final h = await ppHarness(tester, size: const Size(420, 1600));
      h.server.offline = true;
      locator.registerSingleton<AuthNotifier>(_Auth());
      registerBelajarMenu();
      await tester.runAsync(() async {
        await h.maps.claim('acc-1');
        await h.addMap();
        await h.hunts.put(readyHunt());
      });
      h.families.family = _other;
      await pumpPp(
        tester,
        BelajarTab(
          kartuArBuilder: (_, _) => const SizedBox(),
          dongengBuilder: (_, _) => const SizedBox(),
        ),
      );
      expect(find.text('1 perburuan siap'), findsNothing);
      await finishPp(tester);
    });
  });

  testWidgets('logout before the flags arrive removes received hunts', (
    tester,
  ) async {
    final h = await ppHarness(tester);
    final auth = _Auth();
    locator.registerSingleton<AuthNotifier>(auth);
    await tester.runAsync(() async {
      await h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt()));
      watchPpSession(locator);
      auth.signOut();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await h.shares.ids(), isEmpty);
    });
  });

  testWidgets('a start while signed out removes leftover received hunts', (
    tester,
  ) async {
    final h = await ppHarness(tester);
    locator.registerSingleton<AuthNotifier>(_Auth()..signedIn = false);
    await tester.runAsync(() async {
      await h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt()));
      watchPpSession(locator);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await h.shares.ids(), isEmpty);
    });
  });

  testWidgets('a revoked hunt goes even when another refresh step fails', (
    tester,
  ) async {
    final h = await ppHarness(
      tester,
      server: FakeServer(
        (c) => c.path == '/pp/maps/$mapId/hunts'
            ? Reply.error(429, 'RATE_LIMITED')
            : _quiet(c),
      ),
    );
    await tester.runAsync(() async {
      await h.addMap();
      await h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt()));
      final hub = locator<HubCubit>();
      await hub.load();
      expect(await h.shares.ids(), isEmpty);
      await hub.close();
    });
  });

  testWidgets('a map deleted elsewhere takes its recordings with it', (
    tester,
  ) async {
    final h = await ppHarness(
      tester,
      server: FakeServer(
        (c) => c.path == '/pp/maps'
            ? const Reply(200, {
                'data': <Object>[],
                'deleted': [mapId],
              })
            : _quiet(c),
      ),
    );
    await tester.runAsync(() async {
      await h.addMap();
      await h.hunts.put(readyHunt());
      final voice = File('${h.media.path}/$huntId/voice.aac')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1]);
      await locator<MapSync>().syncAll();
      expect(await h.maps.all(), isEmpty);
      expect(voice.existsSync(), isFalse);
    });
  });

  testWidgets('handing the phone to the child drops the gate token', (
    tester,
  ) async {
    await playPhone(tester);
    expect(locator<ServerParentGate>().cachedToken, isNotNull);
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    expect(locator<ServerParentGate>().cachedToken, isNull);
    await finishPp(tester);
  });

  group('received hunts on disk', () {
    late Directory root;

    setUp(() => root = tempDir());
    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    List<File> files() =>
        root.listSync(recursive: true).whereType<File>().toList();

    ShareStore store([MemorySecrets? secrets]) => ShareStore(
      db: memoryDb(),
      secrets: secrets ?? MemorySecrets(),
      mediaRoot: () async => root,
    );

    test('a download finishing after logout keeps nothing', () async {
      final shares = store();
      final answer = Completer<void>();
      final server = FakeServer(
        (c) => c.path.endsWith('/snapshot')
            ? Reply.data({
                'access_until': '2099-01-01T00:00:00Z',
                'snapshot': {
                  'clues': [
                    {'id': uuid(1), 'voice_url': '$apiBase/pp/media/v'},
                  ],
                },
              })
            : const Reply(200, <int>[1]),
      );
      final api = _Held(server, answer.future);
      final download = shares.download(api, shareId);
      await shares.purgeAll();
      answer.complete();
      expect(await download, isFalse);
      expect(await shares.ids(), isEmpty);
      expect(files(), isEmpty);
    });

    test('a write that fails leaves no untracked file', () async {
      final shares = store();
      await expectLater(
        shares.save(
          shareId,
          DateTime.utc(2099),
          {'a': 1},
          {
            'ok': Uint8List.fromList([1]),
            'ok.bin/child': Uint8List.fromList([2]),
          },
        ),
        throwsA(anything),
      );
      expect(files(), isEmpty);
    });

    test('a new copy leaves no file of the old one', () async {
      final shares = store();
      await shares.save(
        shareId,
        DateTime.utc(2099),
        {'a': 1},
        {
          'old': Uint8List.fromList([1]),
        },
      );
      await shares.save(shareId, DateTime.utc(2099), {'a': 2});
      expect(
        [for (final f in files()) f.uri.pathSegments.last],
        ['snapshot.bin'],
      );
    });

    test('two first downloads share one key', () async {
      final shares = store(_SlowSecrets());
      await Future.wait([
        shares.save(shareId, DateTime.utc(2099), {'a': 1}),
        shares.save(uuid(7), DateTime.utc(2099), {'a': 2}),
      ]);
      expect(await shares.load(shareId), isNotNull);
      expect(await shares.load(uuid(7)), isNotNull);
    });
  });

  test('an item id from a document never leaves the pack folder', () async {
    final root = tempDir();
    addTearDown(() => root.deleteSync(recursive: true));
    final db = memoryDb();
    final packs = PackCache(
      api: FakeServer().api(),
      db: db,
      root: () async => root,
    );
    await packs.install(bundledPackBytes());
    File('${root.path}/secret.svg').writeAsStringSync('<svg/>');
    final pack = await packs.current();
    expect(pack.svg('../../secret'), isNull);
    expect(utf8.decode(pack.svg(pack.components.keys.first)!), isNotEmpty);
  });
}
