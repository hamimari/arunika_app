import 'package:arunika_app/features/peta_petualangan/bloc/play_source.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'ui_fakes.dart';

/// The snapshot exactly as the backend serialises it
/// (petualangan.SnapshotMap, SnapshotLayer, SnapshotClue): no `by`, no
/// `strokes`, `base` may be null, empty optional keys are omitted.
Map<String, dynamic> _clue(int n, {bool treasure = false}) => {
  'id': uuid(n),
  'position': n,
  'is_treasure': treasure,
  'layer': 'luar',
  'x': 2 + n,
  'y': 5,
  'anchor_component': n == 1 ? 'pohon' : null,
  'room_name': null,
  'text': 'Cari di sini $n',
  'has_voice': false,
  'voice_ms': null,
  'crosses_door': null,
};

final _snapshot = <String, dynamic>{
  'schema': 1,
  'title': 'Harta Karun',
  'from': 'teman',
  'map': {
    'name': 'Peta dari teman',
    'grid': {'cols': 14, 'rows': 18, 'cell': 25},
    'pack': {'id': 'komponen', 'version': 0},
    'layers': [
      {
        'id': 'luar',
        'kind': 'outside',
        'base': null,
        'items': [
          {'id': 'i1', 'c': 'pohon', 'x': 3, 'y': 5, 'rot': 0},
        ],
        'paths': <Object>[],
        'labels': <Object>[],
        'rooms': <Object>[],
      },
    ],
    'doors': <Object>[],
  },
  'clues': [_clue(1), _clue(2, treasure: true)],
  'clue_count': 2,
};

void main() {
  test('a snapshot in the server shape can be played', () async {
    final db = memoryDb();
    addTearDown(() async => (await db.database).close());
    final media = tempDir();
    final shares = ShareStore(
      db: db,
      secrets: MemorySecrets(),
      mediaRoot: () async => media,
    );
    await shares.save(shareId, DateTime.utc(2099), _snapshot);
    final hunt = await loadReceivedHunt(
      shareId,
      shares: shares,
      packs: FakePacks(db),
    );
    expect(hunt, isNotNull);
    expect(hunt!.title, 'Harta Karun');
    expect(hunt.clues, hasLength(2));
    expect(hunt.clues.first.anchorComponent, 'pohon');
    expect(hunt.doc.layer('luar')!.items.single.c, 'pohon');
  });
}
