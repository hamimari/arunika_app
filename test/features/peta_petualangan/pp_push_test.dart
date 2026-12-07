import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate_screen.dart';
import 'package:arunika_app/data/api/notification_api.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_bagikan_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_beranda_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_buat_hunt_page.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:arunika_app/services/push_link.dart';
import 'package:arunika_app/services/push_notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_belajar_menu.dart';
import 'fakes.dart';
import 'harness.dart';
import 'ready_hunt.dart';

class _Messaging extends Mock implements FirebaseMessaging {}

class _Notifications extends Mock implements NotificationApi {}

class _Auth extends AuthNotifier {
  @override
  bool get isLoggedIn => true;
}

PushLink _link(String target, [String id = '']) => PushLink(
  PushLinkType.pp,
  id,
  target: target,
  notificationId: 'n-1',
);

void main() {
  late _Messaging messaging;
  late _Notifications notifications;

  Future<(PpHarness, PushNotificationService)> setUpApp(
    WidgetTester tester, {
    bool enabled = true,
    bool shell = true,
  }) async {
    final server = FakeServer((c) {
      if (c.path == '/pp/shares/$shareId') {
        return Reply.data({
          'id': shareId,
          'hunt_id': huntId,
          'status': 'active',
        });
      }
      if (c.path == '/pp/hunts/$huntId') {
        return Reply.data(readyHunt().toJson());
      }
      return Reply.error(404, 'NOT_FOUND');
    });
    final h = await ppHarness(
      tester,
      server: server,
      enabled: enabled,
      gatePassed: false,
    );
    messaging = _Messaging();
    notifications = _Notifications();
    when(() => messaging.subscribeToTopic(any())).thenAnswer((_) async {});
    when(
      () => messaging.unsubscribeFromTopic(any()),
    ).thenAnswer((_) async {});
    when(() => notifications.markRead(any())).thenAnswer((_) async {});
    final auth = _Auth();
    final push = PushNotificationService(
      messaging,
      notifications,
      auth,
      locator<FeatureFlagsNotifier>(),
    );
    locator
      ..registerSingleton<AuthNotifier>(auth)
      ..registerSingleton<PushNotificationService>(push);
    registerBelajarMenu();
    if (shell) {
      await tester.pumpWidget(
        MaterialApp(
          home: MainShell(
            key: MainShell.shellKey,
            homeScreen: const Text('home'),
            kartuArBuilder: (_, _) => const SizedBox(),
            dongengBuilder: (_, _) => const SizedBox(),
            tumbuhScreen: const SizedBox(),
            profileScreen: const SizedBox(),
          ),
        ),
      );
      await settle(tester);
    }
    return (h, push);
  }

  Future<void> open(
    WidgetTester tester,
    PushNotificationService push,
    PushLink link,
  ) async {
    push.openLink(link).ignore();
    await settle(tester, 30);
  }

  testWidgets('a join request opens that share behind the gate', (tester) async {
    final (h, push) = await setUpApp(tester);
    await open(tester, push, _link('share', shareId));
    expect(find.byType(ServerParentGateScreen), findsOneWidget);
    expect(find.byType(PpBagikanPage, skipOffstage: false), findsOneWidget);
    expect(h.gateApi.challenges, 1);
    verify(() => notifications.markRead('n-1')).called(1);
    await finishPp(tester);
  });

  testWidgets('a hunt link opens the editor behind the gate', (tester) async {
    final (h, push) = await setUpApp(tester);
    await open(tester, push, _link('hunt', huntId));
    expect(find.byType(ServerParentGateScreen), findsOneWidget);
    expect(find.byType(PpBuatHuntPage, skipOffstage: false), findsOneWidget);
    expect(h.gateApi.challenges, 1);
    await finishPp(tester);
  });

  testWidgets('a received link shows the hub', (tester) async {
    final (h, push) = await setUpApp(tester);
    await open(tester, push, _link('received', shareId));
    expect(find.byType(PpBerandaPage), findsOneWidget);
    expect(h.gateApi.challenges, 0);
    await finishPp(tester);
  });

  testWidgets('content that is gone still lands on the hub', (tester) async {
    final (_, push) = await setUpApp(tester);
    await open(tester, push, _link('share', uuid(99)));
    expect(find.byType(PpBerandaPage), findsOneWidget);
    expect(find.byType(PpBagikanPage), findsNothing);
    await finishPp(tester);
  });

  testWidgets('pack is silent and only checks for a pack', (tester) async {
    final (h, push) = await setUpApp(tester);
    await open(tester, push, _link('pack'));
    expect(h.packs.checks, 1);
    expect(find.byType(PpBerandaPage), findsNothing);
    verifyNever(() => notifications.markRead(any()));
    await finishPp(tester);
  });

  testWidgets('nothing happens while the flag is off', (tester) async {
    final (h, push) = await setUpApp(tester, enabled: false);
    await open(tester, push, _link('pack'));
    await open(tester, push, _link('share', shareId));
    expect(h.packs.checks, 0);
    expect(h.server.calls, isEmpty);
    expect(find.byType(PpBerandaPage), findsNothing);
    await push.syncPpTopic();
    verifyNever(() => messaging.subscribeToTopic(any()));
    await finishPp(tester);
  });

  testWidgets('the pack topic follows the flag', (tester) async {
    final (_, push) = await setUpApp(tester, shell: false);
    await push.syncPpTopic();
    await push.syncPpTopic();
    verify(() => messaging.subscribeToTopic('pp_pack')).called(1);
    await finishPp(tester);
  });

  testWidgets('a link that launched the app waits for the shell', (
    tester,
  ) async {
    final (_, push) = await setUpApp(tester, shell: false);
    await open(tester, push, _link('received', shareId));
    expect(find.byType(PpBerandaPage), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: MainShell(
          key: MainShell.shellKey,
          homeScreen: const Text('home'),
          kartuArBuilder: (_, _) => const SizedBox(),
          dongengBuilder: (_, _) => const SizedBox(),
          tumbuhScreen: const SizedBox(),
          profileScreen: const SizedBox(),
        ),
      ),
    );
    push.consumePendingLink();
    await settle(tester, 30);
    expect(find.byType(PpBerandaPage), findsOneWidget);
    await finishPp(tester);
  });
}
