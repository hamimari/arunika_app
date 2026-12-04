import 'package:arunika_app/features/berburu_huruf/bloc/spell.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/photo_privacy.dart';
import 'package:arunika_app/features/berburu_huruf/ui/hub_section.dart';
import 'package:arunika_app/features/berburu_huruf/ui/kamus_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../../helpers/fake_bh.dart';

void main() {
  group('label mapper', () {
    test('accepts at the threshold, keeps weaker ones as candidates', () {
      final sure = matchLabels(const [BhLabel('Ball', 0.8)], fakePack, 'B');
      expect(sure.word, bola);
      final unsure = matchLabels(
        const [BhLabel('ball', 0.79), BhLabel('sofa', 0.7)],
        fakePack,
        'B',
      );
      expect(unsure.word, isNull);
      expect(unsure.likely, [bola]);
      expect(unsure.unmatched, ['sofa']);
      expect(candidatesFor(unsure, fakePack, 'B'), [bola, buku]);
    });

    test('an unsafe object wins over a safer, stronger label', () {
      final m = matchLabels(
        const [BhLabel('ball', 0.95), BhLabel('knife', 0.85)],
        fakePack,
        'B',
      );
      expect(m.word, pisau);
    });
  });

  test('spelling steps cover the word syllable by syllable', () {
    final steps = spellSteps(['bo', 'ne', 'ka']);
    expect([for (final s in steps) (s.start, s.end)], [(0, 2), (2, 4), (4, 6)]);
  });

  test('Susun only takes the next letter', () {
    var p = SusunPuzzle('bola', tiles: ['a', 'l', 'o', 'b']);
    expect(p.tap(0), isNull);
    for (final i in [3, 2, 1, 0]) {
      p = p.tap(i)!;
    }
    expect(p.done, isTrue);
    expect(p.reset().filled, 0);
    expect(SusunPuzzle('ab').tiles.join(), anyOf('ab', 'ba'));
  });

  test('uploaded photos are shrunk, faces blurred', () {
    final source = img.Image(width: 1200, height: 800);
    for (final p in source) {
      p.r = (p.x ~/ 10).isEven ? 255 : 0;
    }
    final bytes = img.encodePng(source);
    final out = img.decodeImage(
      sanitizePhoto(bytes, [(left: 300, top: 200, width: 400, height: 400)])!,
    )!;
    expect(out.width, bhUploadMaxSide);
    // The stripes are gone inside the face box but not outside it.
    num spread(int y) {
      final reds = [for (var x = 150; x < 200; x++) out.getPixel(x, y).r];
      reds.sort();
      return reds.last - reds.first;
    }

    expect(spread(170), lessThan(spread(10)));
    expect(sanitizePhoto(img.encodePng(source).sublist(0, 4), []), isNull);
  });

  test('the mission letter prefers letters without a word', () {
    expect(missionLetter(fakePack, {'B'}, DateTime(2026, 12, 4)), 'G');
    expect(missionLetter(const BhPack(), {}, DateTime(2026, 12, 4)), isNull);
  });

  group('repository', () {
    late FakeBhApi api;
    late BhRepository repo;

    setUp(() {
      api = FakeBhApi();
      repo = BhRepository(
        api,
        tempBhStorage(),
        now: () => DateTime.utc(2026, 12, 4, 3),
      );
    });

    test('caches the pack by ETag and keeps it offline', () async {
      expect((await repo.syncPack()).words, hasLength(4));
      expect((await repo.syncPack()).words, hasLength(4));
      api.offline = true;
      expect((await repo.syncPack()).byId(1)?.word, 'bola');
    });

    test('a free child gets one offline hunt, synced in order', () async {
      await repo.quota('c1');
      api.offline = true;
      final hunt = await repo.startHunt('c1', letter: 'B');
      expect(hunt.offline, isTrue);
      await repo.recordCheck(
        'c1',
        id: 'k1',
        huntId: hunt.id,
        source: 'device',
        wordId: 1,
      );
      await expectLater(
        repo.startHunt('c1', letter: 'B'),
        throwsA(isA<BhPaywallException>()),
      );
      expect(await repo.pending('c1'), hasLength(2));

      api.offline = false;
      await repo.flush('c1');
      expect(api.calls.sublist(api.calls.length - 2), ['hunt', 'check']);
      expect(api.bodies.first['offline_token'], 'tok');
      expect(await repo.pending('c1'), isEmpty);
    });

    test('level 2 needs a connection', () async {
      api.offline = true;
      await expectLater(
        repo.startHunt('c1', letter: 'B', level: 2),
        throwsA(isA<BhUnavailableException>()),
      );
    });

    test('402 opens the paywall with its reason', () async {
      api
        ..failStatus = 402
        ..failBody = {'reason': 'quota'};
      await expectLater(
        repo.startHunt('c1', letter: 'B'),
        throwsA(
          isA<BhPaywallException>().having((e) => e.reason, 'reason', 'quota'),
        ),
      );
    });

    test('Kamus keeps photos on the phone and never unsafe words', () async {
      await repo.saveToKamus('c1', pisau);
      await repo.saveToKamus('c1', bola);
      await repo.saveToKamus('c1', bola);
      final entries = await repo.kamus('c1');
      expect(entries.single.count, 2);
      expect(api.bodies.last.containsKey('photo_path'), isFalse);
      await repo.deletePhotos('c1');
      expect((await repo.localKamus('c1')).single.photoPath, isNull);
      await repo.wipe();
      expect(await repo.localKamus('c1'), isEmpty);
      expect(
        String.fromCharCodes((await buildKamusPdf('Dina', entries)).take(4)),
        '%PDF',
      );
    });

    test('ids are v4 UUIDs', () {
      expect(
        bhUuid(),
        matches(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'),
      );
      expect(bhJakartaDay(DateTime.utc(2026, 12, 3, 18)), '2026-12-04');
    });
  });
}
