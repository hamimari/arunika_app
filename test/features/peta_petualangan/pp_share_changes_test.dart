import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/hub_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/join_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/share_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/play_queue.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_bagikan_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'ready_hunt.dart';
import 'received_server.dart';
import 'share_server.dart';

Future<void> _keep(PpHarness h) =>
    h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt()));

Reply _startRefused(Call c, String code) =>
    c.path == '/pp/shares/$shareId/plays'
    ? Reply.error(410, code)
    : Reply.data(<String, Object>{});

void main() {
  test('paused is read from both share shapes', () {
    final owner = PpShareOwner.fromJson({'id': 'a', 'paused': true});
    final guest = PpShareGuest.fromJson({
      'share_id': 'a',
      'status': 'approved',
      'paused': true,
    });
    expect(owner.paused, isTrue);
    expect(guest.paused, isTrue);
    expect(guest.playable, isFalse);
  });

  testWidgets('a paused hunt loses its copy and returns once resumed', (
    tester,
  ) async {
    final backend = ReceivedServer();
    final h = await ppHarness(tester, server: backend.server);
    await tester.runAsync(() async {
      await _keep(h);
      backend.paused = true;
      final hub = locator<HubCubit>();
      await hub.load();
      expect(await h.shares.ids(), isEmpty);
      expect(hub.state.received, isEmpty);
      expect(hub.state.waiting.single.paused, isTrue);
      expect(
        backend.server.lines,
        isNot(contains('GET /pp/shares/$shareId/snapshot')),
      );

      backend.paused = false;
      await hub.refresh();
      expect(await h.shares.ids(), [shareId]);
      expect(hub.state.received, hasLength(1));
      expect(hub.state.waiting, isEmpty);
      await hub.close();
    });
  });

  testWidgets('SHARE_PAUSED on the snapshot deletes the copy', (tester) async {
    final h = await ppHarness(
      tester,
      server: FakeServer((_) => Reply.error(410, 'SHARE_PAUSED')),
    );
    await tester.runAsync(() async {
      await _keep(h);
      expect(await h.shares.download(h.server.api(), shareId), isFalse);
      expect(await h.shares.ids(), isEmpty);
    });
  });

  for (final code in ['SHARE_PAUSED', 'SHARE_ENDED']) {
    testWidgets('$code on play start deletes the copy', (tester) async {
      final h = await ppHarness(
        tester,
        server: FakeServer((c) => _startRefused(c, code)),
      );
      await tester.runAsync(() async {
        await _keep(h);
        final plays = locator<PlayQueue>();
        await plays.start(
          shareId: shareId,
          playId: uuid(5),
          at: DateTime.utc(2026, 12, 8),
        );
        await plays.flush();
        expect(await h.shares.ids(), isEmpty);
        expect(await plays.pending(), isEmpty);
      });
    });
  }

  testWidgets('a child is told a paused hunt is being updated', (tester) async {
    final h = await ppHarness(
      tester,
      server: FakeServer((c) => _startRefused(c, 'SHARE_PAUSED')),
    );
    await tester.runAsync(() => _keep(h));
    await pumpPp(tester, const PpMainPage(shareId: shareId));
    await settle(tester, 20);
    expect(find.text(PpStrings.sharedUpdating), findsOneWidget);
    expect(find.byKey(const ValueKey('pp-clue-body')), findsNothing);
    await finishPp(tester);
  });

  testWidgets('joining a paused hunt waits and says why', (tester) async {
    final backend = ReceivedServer()..paused = true;
    await ppHarness(tester, server: backend.server);
    await tester.runAsync(() async {
      final join = locator<JoinCubit>();
      '123456'.split('').forEach((d) => join.digit(int.parse(d)));
      await join.lookup(() async => 'gate');
      join.setLabel('Keluarga Bima');
      await join.join(() async => 'gate');
      await join.check();
      expect(join.state.phase, JoinPhase.waiting);
      expect(join.state.message, PpStrings.sharedUpdating);
      backend.paused = false;
      await join.check();
      expect(join.state.phase, JoinPhase.approved);
      await join.close();
    });
  });

  testWidgets('an unreviewed share can be sent again', (tester) async {
    final backend = ShareServer()
      ..shares.add({
        'id': shareId,
        'hunt_id': huntId,
        'status': 'ended',
        'access_until': null,
      });
    final h = await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 2200),
    );
    await tester.runAsync(() => h.hunts.put(readyHunt()));
    await pumpPp(tester, const PpBagikanPage(huntId: huntId));
    expect(find.text(PpStrings.reviewExpired), findsOneWidget);
    await tapAndSettle(tester, find.text('Bagikan lagi'));
    expect(backend.server.lines, contains('POST /pp/hunts/$huntId/shares'));
    expect(find.text(PpStrings.reviewExpired), findsNothing);
    await finishPp(tester);
  });

  testWidgets('a share that ran its 7 days offers nothing', (tester) async {
    final backend = ShareServer()
      ..shares.add({
        'id': shareId,
        'hunt_id': huntId,
        'status': 'ended',
        'access_until': '2026-12-01T00:00:00Z',
      });
    final h = await ppHarness(tester, server: backend.server);
    await tester.runAsync(() => h.hunts.put(readyHunt()));
    await pumpPp(tester, const PpBagikanPage(huntId: huntId));
    expect(find.text(PpStrings.reviewExpired), findsNothing);
    await finishPp(tester);
  });

  testWidgets('the owner sees that a share is paused', (tester) async {
    final backend = ShareServer()
      ..shares.add({
        'id': shareId,
        'hunt_id': huntId,
        'status': 'active',
        'paused': true,
      });
    final h = await ppHarness(
      tester,
      server: backend.server,
      size: const Size(420, 2200),
    );
    await tester.runAsync(() => h.hunts.put(readyHunt()));
    await pumpPp(tester, const PpBagikanPage(huntId: huntId));
    expect(find.text(PpStrings.sharePaused), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('direction controls are removed from names', (tester) async {
    final backend = ReceivedServer();
    await ppHarness(tester, server: backend.server);
    await tester.runAsync(() async {
      await backend.server.api().join('tok', 'Bu\u202Edi\u2066', 'gate');
      expect(backend.server.calls.single.json['family_label'], 'Budi');
    });
  });

  testWidgets('a refused name is explained', (tester) async {
    await ppHarness(
      tester,
      server: FakeServer(
        (c) => c.path.endsWith('/lookup')
            ? Reply.data({'lookup_token': 't', 'preview': <String, Object>{}})
            : Reply.error(422, 'VALIDATION_FAILED', {'field': 'family_label'}),
      ),
    );
    await tester.runAsync(() async {
      final join = locator<JoinCubit>();
      '123456'.split('').forEach((d) => join.digit(int.parse(d)));
      await join.lookup(() async => 'gate');
      join.setLabel('Keluarga');
      await join.join(() async => 'gate');
      expect(join.state.message, PpStrings.nameInvalid);
      await join.close();
    });
  });

  testWidgets('removing a family removes its hunts from this phone', (
    tester,
  ) async {
    final h = await ppHarness(tester, server: ShareServer().server);
    await tester.runAsync(() async {
      await _keep(h);
      await h.hunts.put(readyHunt());
      final share = locator<ShareCubit>(param1: huntId);
      await share.load();
      await share.removeLink(
        PpFamilyLink(uuid(7), 'Keluarga Nadia'),
        () async => 'gate',
      );
      expect(await h.shares.ids(), isEmpty);
      await share.close();
    });
  });
}
