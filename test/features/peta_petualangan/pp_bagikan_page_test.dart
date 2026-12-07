import 'package:arunika_app/core/parent_gate/server_parent_gate_screen.dart';
import 'package:arunika_app/features/peta_petualangan/ui/pp_bagikan_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'harness.dart';
import 'ready_hunt.dart';
import 'share_server.dart';

void main() {
  const size = Size(420, 2200);

  Future<(PpHarness, ShareServer)> open(
    WidgetTester tester, {
    ShareServer? backend,
    bool voice = false,
    bool gatePassed = true,
  }) async {
    final shares = backend ?? ShareServer();
    final h = await ppHarness(
      tester,
      server: shares.server,
      size: size,
      gatePassed: gatePassed,
    );
    final hunt = readyHunt();
    await tester.runAsync(
      () => h.hunts.put(
        voice
            ? hunt.copyWith(
                clues: [
                  hunt.clues.first.copyWith(hasVoice: true),
                  ...hunt.clues.skip(1),
                ],
              )
            : hunt,
      ),
    );
    await pumpPp(tester, const PpBagikanPage(huntId: huntId));
    return (h, shares);
  }

  testWidgets('shared and never-shared lists', (tester) async {
    await open(tester);
    for (final line in [
      'Yang dibagikan',
      '✓ Gambar peta',
      '✓ 4 petunjuk',
      '✕ Foto apa pun',
      '✕ Alamat, lokasi',
      '✕ Nama lengkap',
    ]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    expect(find.text('✓ Rekaman suara'), findsNothing);
    await finishPp(tester);
  });

  testWidgets('recorded clues are listed as shared', (tester) async {
    await open(tester, voice: true);
    expect(find.text('✓ Rekaman suara'), findsOneWidget);
    await finishPp(tester);
  });

  testWidgets('nickname switch text', (tester) async {
    await open(tester);
    expect(find.text('Tampilkan nama panggilan "Hamiz"'), findsOneWidget);
    expect(
      find.text('Mati: peta tampil sebagai "Peta dari teman"'),
      findsOneWidget,
    );
    bool value() =>
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    expect(value(), isTrue);
    await tapAndSettle(tester, find.byType(SwitchListTile));
    expect(value(), isFalse);
    await finishPp(tester);
  });

  testWidgets('sharing needs the gate first', (tester) async {
    final (_, backend) = await open(tester, gatePassed: false);
    expect(find.byType(ServerParentGateScreen), findsOneWidget);
    expect(find.text('Yang dibagikan'), findsNothing);
    expect(backend.server.calls, isEmpty);
    await finishPp(tester);
  });

  testWidgets('code, families, approval and revoke', (tester) async {
    final backend = ShareServer()
      ..links.add({'id': uuid(7), 'label': 'Keluarga Nadia'});
    await open(tester, backend: backend);
    await tapAndSettle(tester, find.text('Buat kode'));
    expect(find.text('4 8 2 9 1 3'), findsOneWidget);

    (backend.shares.single['members'] as List).add({
      'id': uuid(8),
      'label': 'Keluarga Bima',
      'status': 'requested',
    });
    await tapAndSettle(tester, find.text('Buat kode baru'));
    expect(find.text('7 7 5 5 3 3'), findsOneWidget);
    expect(find.text('Keluarga Bima · minta izin'), findsOneWidget);
    await tapAndSettle(tester, find.text('Setujui'));
    await tapAndSettle(tester, find.text('Tolak'));
    await tapAndSettle(tester, find.text('Kirim'));
    expect(find.text('Terkirim ke Keluarga Nadia.'), findsOneWidget);
    await tapAndSettle(
      tester,
      find.byTooltip('Hapus teman Keluarga Nadia'),
    );
    await tapAndSettle(tester, find.text('Cabut'));
    expect(
      backend.server.lines,
      containsAll([
        'POST /pp/shares/$shareId/members/${uuid(8)}/approve',
        'POST /pp/shares/$shareId/members/${uuid(8)}/decline',
        'POST /pp/shares/$shareId/invites',
        'DELETE /pp/family-links/${uuid(7)}',
        'DELETE /pp/shares/$shareId',
      ]),
    );
    await finishPp(tester);
  });

  testWidgets('a held share waits for the arunika team', (tester) async {
    final backend = ShareServer()..status = 'pending_review';
    await open(tester, backend: backend);
    await tapAndSettle(tester, find.text('Buat kode'));
    expect(find.text('Menunggu pemeriksaan tim arunika'), findsWidgets);
    expect(find.byKey(const ValueKey('pp-share-code')), findsNothing);
    expect(find.text('Buat kode'), findsNothing);
    await finishPp(tester);
  });
}
