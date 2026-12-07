import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_beranda_page.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_belajar_menu.dart';
import 'harness.dart';
import 'ready_hunt.dart';

class _Auth extends AuthNotifier {
  final bool signedIn;
  _Auth(this.signedIn);

  @override
  bool get isLoggedIn => signedIn;
}

void main() {
  const card = ValueKey('belajar-peta-card');

  /// The real Belajar tab, as the shell builds it.
  Future<PpHarness> open(
    WidgetTester tester, {
    bool enabled = true,
    bool signedIn = true,
    bool ready = false,
  }) async {
    final h = await ppHarness(
      tester,
      enabled: enabled,
      size: const Size(420, 1600),
    );
    h.server.offline = true;
    locator.registerSingleton<AuthNotifier>(_Auth(signedIn));
    registerBelajarMenu();
    if (ready) {
      await tester.runAsync(() async {
        await h.addMap();
        await h.hunts.put(readyHunt());
      });
    }
    await pumpPp(
      tester,
      BelajarTab(
        kartuArBuilder: (_, _) => const SizedBox(),
        dongengBuilder: (_, _) => const SizedBox(),
      ),
    );
    return h;
  }

  testWidgets('title and subtitle', (tester) async {
    final h = await open(tester);
    expect(
      find.descendant(
        of: find.byKey(card),
        matching: find.text('Peta Petualangan'),
      ),
      findsOneWidget,
    );
    expect(
      find.text('Gambar petamu, sembunyikan harta karun!'),
      findsOneWidget,
    );

    await tester.runAsync(() async {
      await h.addMap();
      await h.hunts.put(readyHunt());
    });
    await settle(tester);
    expect(find.text('1 perburuan siap'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('opens the hub inside the Belajar tab', (tester) async {
    await open(tester, ready: true);
    expect(find.text('1 perburuan siap'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(card));
    expect(find.byType(PpBerandaPage), findsOneWidget);
    expect(find.text('SIAP DIMAINKAN'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('hidden, and nothing requested, while the flag is off', (
    tester,
  ) async {
    final h = await open(tester, enabled: false);
    expect(find.byKey(card), findsNothing);
    expect(h.server.calls, isEmpty);
    await finishPp(tester);
  });

  testWidgets('a guest is asked to sign in', (tester) async {
    await open(tester, signedIn: false);
    await tapAndSettle(tester, find.byKey(card));
    expect(find.byType(PpBerandaPage), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    await finishPp(tester);
  });
}
