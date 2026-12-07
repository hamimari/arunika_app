import 'package:arunika_app/features/peta_petualangan/ui/pp_main_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'play_setup.dart';

void main() {
  testWidgets('no future clue', (tester) async {
    final semantics = tester.ensureSemantics();
    await playPhone(tester);
    await pumpPp(tester, const PpMainPage(huntId: huntId));

    /// Everything a screen reader could say.
    String spoken() {
      final out = StringBuffer();
      bool visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        out.writeln('${data.label} | ${data.value} | ${data.hint}');
        node.visitChildren(visit);
        return true;
      }

      visit(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      return out.toString();
    }

    const later = ['Dekat tempat duduk', 'Cari yang harum', 'Hartanya di sini'];
    var heard = spoken();
    expect(heard, contains('Tempat kamu tidur'));
    for (final text in later) {
      expect(heard, isNot(contains(text)));
      expect(find.textContaining(text), findsNothing);
    }
    // No pin, found tick or position of a clue still hidden.
    expect(heard, isNot(contains('Titik')));
    expect(heard, isNot(contains('Sudah ditemukan')));

    await findClue(tester);
    heard = spoken();
    expect(heard, contains('Sudah ditemukan 1'));
    expect(heard, isNot(contains('Sudah ditemukan 2')));
    expect(heard, isNot(contains('Titik')));
    expect(heard, isNot(contains('Cari yang harum')));
    semantics.dispose();
    await finishPp(tester);
  });
}
