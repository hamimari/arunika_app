import 'dart:io';

import 'package:flutter/material.dart';

import 'package:arunika_app/features/peta_petualangan/ui/pp_gambar_page.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'play_setup.dart';

final _money = RegExp(
  r'premium|langganan|berlangganan|beli|bayar|harga|\bRp\b',
  caseSensitive: false,
);

void main() {
  void noOffer() {
    expect(find.textContaining(_money), findsNothing);
    expect(find.text('HALAMAN PREMIUM'), findsNothing);
  }

  testWidgets('drawing on a free account shows no offer', (tester) async {
    final h = await playPhone(tester);
    expect(h.families.family.premium, isFalse);
    await pumpPp(tester, const PpGambarPage(mapId: mapId));
    noOffer();
    for (final tab in ['gambar', 'jalur', 'penanda']) {
      await tapAndSettle(tester, find.byKey(ValueKey('pp-tab-$tab')));
      noOffer();
    }
    await finishPp(tester);
  });

  testWidgets('playing and the treasure show no offer', (tester) async {
    await playPhone(tester);
    await pumpPp(tester, const PpMainPage(huntId: huntId));
    noOffer();
    await findClue(tester);
    await findClue(tester);
    noOffer();
    await tapAndSettle(tester, find.byKey(const ValueKey('pp-door-banner')));
    await findClue(tester);
    await findClue(tester);
    expect(find.text('Harta karun ketemu!'), findsOneWidget);
    noOffer();
    await finishPp(tester);
  });

  test('child screens cannot even reach the purchase route', () {
    for (final name in ['pp_gambar_page', 'pp_main_page', 'pp_harta_page']) {
      final code = File(
        'lib/features/peta_petualangan/ui/$name.dart',
      ).readAsStringSync();
      expect(code, isNot(contains('openPremium')), reason: name);
      expect(code, isNot(contains('/premium')), reason: name);
    }
    // And the one way there asks the gate first.
    final navigation = File(
      'lib/features/peta_petualangan/ui/pp_navigation.dart',
    ).readAsStringSync();
    expect(
      navigation.indexOf('askGate(context)()'),
      lessThan(navigation.indexOf("push('/premium')")),
    );
  });
}
