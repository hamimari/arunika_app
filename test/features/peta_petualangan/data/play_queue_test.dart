import 'package:arunika_app/features/peta_petualangan/data/play_queue.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_models.dart';
import 'package:arunika_app/features/peta_petualangan/data/trophy_sink.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

void main() {
  late PpDb db;
  late FakeServer server;
  late LocalTrophySink trophies;
  late PlayQueue queue;
  final at = DateTime.utc(2026, 12, 8, 10);
  final playId = uuid(5);

  Reply ok(Call call) => call.path.endsWith('/finish')
      ? Reply.data({
          'trophy': {
            'play_id': playId,
            'title': 'Harta',
            'finished_at': at.toIso8601String(),
            'number': 4,
          },
        })
      : Reply.data({'found': 1});

  Future<void> whole() async {
    await queue.start(huntId: huntId, playId: playId, childId: null, at: at);
    await queue.progress(playId, 1, at);
    await queue.finish(
      playId,
      found: 3,
      at: at,
      durationSeconds: 90000,
      crossedLayers: true,
    );
  }

  setUp(() {
    db = memoryDb();
    server = FakeServer(ok);
    trophies = LocalTrophySink(db);
    queue = PlayQueue(db: db, api: server.api(), trophies: trophies);
  });

  tearDown(() => db.close());

  test('sends in order once online', () async {
    server.offline = true;
    await whole();
    await queue.flush();
    expect(await queue.pending(), hasLength(3));

    server.offline = false;
    server.calls.clear();
    await queue.flush();
    expect(server.lines, [
      'POST /pp/hunts/$huntId/plays',
      'POST /pp/plays/$playId/progress',
      'POST /pp/plays/$playId/finish',
    ]);
    expect(server.calls.last.json['duration_s'], 86400);
    expect(await queue.pending(), isEmpty);
    expect((await trophies.list()).single.number, 4);
  });

  test('retries are idempotent', () async {
    await whole();
    var fail = true;
    server.handle = (call) {
      // The server did the work but the answer was lost.
      if (call.path.endsWith('/finish') && fail) {
        fail = false;
        return const Reply(0);
      }
      return ok(call);
    };
    await queue.flush();
    expect(await queue.pending(), hasLength(1));
    await queue.flush();
    await queue.flush();

    final finishes = server.calls.where((c) => c.path.endsWith('/finish'));
    expect(finishes, hasLength(2));
    expect(finishes.first.json, finishes.last.json);
    expect(finishes.first.path, finishes.last.path);
    // The play id is minted on the phone, so a repeat is the same play.
    expect(server.calls.first.json['id'], playId);
    expect(await trophies.list(), hasLength(1));
    expect(await trophies.add((await trophies.list()).single), 1);
  });

  test('a refused play drops its later calls only', () async {
    await whole();
    await queue.start(shareId: shareId, playId: uuid(6), at: at);
    server.handle = (call) => call.path == '/pp/hunts/$huntId/plays'
        ? Reply.error(409, 'HUNT_NOT_READY')
        : ok(call);
    await queue.flush();
    expect(server.lines, [
      'POST /pp/hunts/$huntId/plays',
      'POST /pp/shares/$shareId/plays',
    ]);
    expect(await queue.pending(), isEmpty);
  });

  for (final status in [401, 429, 503]) {
    test('keeps the queue on $status', () async {
      await whole();
      server.handle = (_) => Reply.error(status, 'LATER');
      await queue.flush();
      expect(await queue.pending(), hasLength(3));
      expect(server.calls, hasLength(1));
    });
  }

  test('the server trophy list is merged, newest first', () async {
    await trophies.add(PpTrophy(playId: 'a', title: 'A', finishedAt: at));
    await trophies.merge([
      PpTrophy(
        playId: 'b',
        title: 'B',
        finishedAt: at.add(const Duration(days: 1)),
      ),
      PpTrophy(playId: 'a', title: 'A2', finishedAt: at),
    ]);
    expect((await trophies.list()).map((t) => t.title), ['B', 'A2']);
  });
}
