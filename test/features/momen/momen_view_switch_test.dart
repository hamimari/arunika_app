import 'package:arunika_app/features/momen/data/momen_view_prefs.dart';
import 'package:arunika_app/features/momen/ui/momen_view_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Widget app() => const MaterialApp(
    home: Scaffold(body: MomenViewSwitch(total: 13, map: Text('PETA VIEW'), timeline: Text('LINIMASA VIEW'))),
  );

  testWidgets('opens on the map and remembers the other choice', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('PETA VIEW'), findsOneWidget);
    expect(find.text('13 momen'), findsOneWidget);

    await tester.tap(find.text('Linimasa'));
    await tester.pumpAndSettle();
    expect(find.text('LINIMASA VIEW'), findsOneWidget);
    expect(await MomenViewPrefs.load(), MomenView.timeline);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('LINIMASA VIEW'), findsOneWidget);
  });
}
