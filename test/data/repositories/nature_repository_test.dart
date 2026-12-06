import 'dart:typed_data';

import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/services/nature/journal_store.dart';
import 'package:arunika_app/services/nature/nature_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/fake_nature_api.dart';

void main() {
  // sqflite needs the FFI implementation to run outside a device.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<NatureJournalStore> store() =>
      NatureJournalStore.open(path: inMemoryDatabasePath);

  final jpeg = Uint8List.fromList([1, 2, 3, 4]);

  group('identify', () {
    test(
      'uploads through the backend when there is no presigned URL',
      () async {
        final api = FakeNatureApi();
        final repo = NatureRepository(api);
        final answer = await repo.identify(
          'c1',
          jpeg: jpeg,
          groupHint: 'flower',
        );

        expect(
          api.calls,
          containsAllInOrder(['upload', 'upload-data', 'identify']),
        );
        expect(api.uploadedBytes, jpeg);
        expect(answer.name, 'Bunga Mawar');
        expect(answer.safety.level, NatureSafety.ok);
      },
    );

    test('uploads straight to storage when one is given', () async {
      final api = FakeNatureApi()..uploadUrl = 'https://storage.test/put';
      final repo = NatureRepository(api);
      await repo.identify('c1', jpeg: jpeg);

      expect(api.calls, contains('put'));
      expect(api.calls, isNot(contains('upload-data')));
    });

    test('maps a refusal to the block the app shows', () async {
      final api = FakeNatureApi()
        ..failures['upload'] = FakeNatureApi.coded(403, 'CONSENT_REQUIRED');
      final repo = NatureRepository(api);

      await expectLater(
        repo.identify('c1', jpeg: jpeg),
        throwsA(
          isA<NatureException>().having(
            (e) => e.block,
            'block',
            NatureBlock.consentRequired,
          ),
        ),
      );
    });
  });

  group('saving a find', () {
    test(
      'a find that cannot be sent is kept and shows in the journal',
      () async {
        final api = FakeNatureApi()
          ..failures['save'] = FakeNatureApi.networkError();
        final db = await store();
        final repo = NatureRepository(api, store: () async => db);
        final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());

        final result = await repo.saveToJournal('c1', answer: answer);
        expect(result, isNull, reason: 'nothing came back from the backend');

        final pending = await db.pending('c1');
        expect(pending, hasLength(1));
        expect(pending.single.speciesId, 'sp-1');

        // The journal shows it straight away, marked as not yet synced.
        api.journal = {...FakeNatureApi.defaultJournal(), 'entries': []};
        final journal = await repo.journal('c1');
        expect(journal.entries.single.name, 'Bunga Mawar');
        expect(journal.entries.single.pendingSync, isTrue);
      },
    );

    test('the same find is only ever sent under one client id', () async {
      final api = FakeNatureApi()
        ..failures['save'] = FakeNatureApi.networkError();
      final db = await store();
      final repo = NatureRepository(api, store: () async => db);
      final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());

      await repo.saveToJournal('c1', answer: answer);
      final queued = (await db.pending('c1')).single.clientId;

      // The next attempt succeeds: it must reuse the id, so the backend
      // treats it as the same save and no second badge is handed out.
      await repo.syncPending('c1');
      expect(api.saveBodies.last['client_id'], queued);
      expect(await db.pending('c1'), isEmpty);
    });

    test('a refusal that will not change is dropped from the queue', () async {
      final api = FakeNatureApi()
        ..failures['save'] = FakeNatureApi.coded(402, 'PURCHASE_REQUIRED');
      final db = await store();
      final repo = NatureRepository(api, store: () async => db);
      final answer = NatureAnswer.fromJson(FakeNatureApi.defaultAnswer());

      await expectLater(
        repo.saveToJournal('c1', answer: answer),
        throwsA(isA<NatureException>()),
      );
      expect(await db.pending('c1'), isEmpty);
    });
  });

  group('journal', () {
    test('falls back to the cached copy when the network is gone', () async {
      final api = FakeNatureApi();
      final db = await store();
      final repo = NatureRepository(api, store: () async => db);

      final first = await repo.journal('c1');
      expect(first.entries, hasLength(1));
      expect(first.level, 2);

      api.failures['journal'] = FakeNatureApi.networkError();
      final offline = await repo.journal('c1');
      expect(offline.entries.single.name, 'Bunga Mawar');
      expect(offline.level, 2);
    });

    test(
      'a refusal with no cache is reported rather than shown empty',
      () async {
        final api = FakeNatureApi()
          ..failures['journal'] = FakeNatureApi.coded(402, 'PURCHASE_REQUIRED');
        final repo = NatureRepository(api, store: () async => await store());

        await expectLater(
          repo.journal('c1'),
          throwsA(
            isA<NatureException>().having(
              (e) => e.block,
              'block',
              NatureBlock.purchaseRequired,
            ),
          ),
        );
      },
    );
  });

  test('a refused capture is reported without failing the round', () async {
    final api = FakeNatureApi()
      ..failures['refused'] = FakeNatureApi.networkError();
    final repo = NatureRepository(api);

    await repo.reportRefused('c1', 'face');
    expect(api.refusals, ['face']);
  });
}
