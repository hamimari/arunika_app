import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/pp_di.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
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

void main() {
  Future<(PpHarness, _Auth)> start(
    WidgetTester tester, {
    bool enabled = true,
  }) async {
    final h = await ppHarness(
      tester,
      enabled: enabled,
      server: FakeServer(
        (c) => c.path == '/pp/maps'
            ? const Reply(200, {'data': <Object>[]})
            : Reply.data(<String, Object>{}),
      ),
    );
    final auth = _Auth();
    locator.registerSingleton<AuthNotifier>(auth);
    await tester.runAsync(
      () => h.shares.save(shareId, DateTime.utc(2099), snapshotOf(readyHunt())),
    );
    await tester.pumpWidget(const SizedBox());
    watchPpSession(locator);
    startPp(locator);
    await settle(tester, 20);
    return (h, auth);
  }

  testWidgets('syncs and checks the pack on start and on resume', (
    tester,
  ) async {
    final (h, _) = await start(tester);
    expect(h.server.lines, contains('GET /pp/maps'));
    expect(h.packs.checks, 1);
    final before = h.server.calls.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester, 20);
    expect(h.server.calls.length, greaterThan(before));
    await finishPp(tester);
  });

  testWidgets('logout removes received hunts', (tester) async {
    final (h, auth) = await start(tester);
    expect(await tester.runAsync(h.shares.ids), [shareId]);
    auth.signOut();
    await settle(tester, 30);
    expect(await tester.runAsync(h.shares.ids), isEmpty);
    await finishPp(tester);
  });

  testWidgets('asks the server nothing while the flag is off', (tester) async {
    final (h, _) = await start(tester, enabled: false);
    expect(h.server.calls, isEmpty);
    expect(h.packs.checks, 0);
    await finishPp(tester);
  });
}
