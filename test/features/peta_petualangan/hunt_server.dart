import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';

import 'fakes.dart';

/// The hunt routes, holding one hunt in memory.
class HuntServer {
  Map<String, dynamic>? hunt;
  final riddles = <Map<String, dynamic>>[
    for (var i = 1; i <= 4; i++)
      {
        'id': uuid(900 + i),
        'component_id': 'kasur',
        'text': 'Teka-teki $i',
      },
  ];
  final ideas = <Map<String, dynamic>>[];

  /// Answers tried first; return null to fall through.
  Reply? Function(Call call)? override;

  late final server = FakeServer(_handle);

  Map<String, dynamic> _store(Hunt h) => hunt = h.toJson();

  Reply _handle(Call c) {
    final special = override?.call(c);
    if (special != null) return special;
    final path = c.path;
    if (path == '/pp/riddles') return Reply.data(riddles);
    if (path == '/pp/ideas') return Reply.data(ideas);
    if (c.method == 'POST' && path.endsWith('/hunts')) {
      return Reply.data(
        _store(
          Hunt(
            id: c.json['id'] as String,
            mapId: path.split('/')[3],
            title: c.json['title'] as String,
            createdBy: c.json['created_by'] as String,
          ),
        ),
        201,
      );
    }
    if (c.method == 'GET' && path.startsWith('/pp/hunts/')) {
      return hunt == null
          ? Reply.error(404, 'HUNT_NOT_FOUND')
          : Reply.data(hunt);
    }
    if (c.method == 'PUT' && path.startsWith('/pp/hunts/')) {
      final old = Hunt.fromJson(hunt!);
      final voices = {for (final k in old.clues) k.id: k.hasVoice};
      final saved = old.copyWith(
        title: c.json['title'] as String,
        rev: old.rev + 1,
        checklist: Checklist.fromJson(
          (c.json['checklist'] as Map).cast<String, dynamic>(),
        ),
        clues: [
          for (final raw in c.json['clues'] as List)
            Clue.fromJson(
              (raw as Map).cast<String, dynamic>(),
            ).copyWith(hasVoice: voices[raw['id']] ?? false),
        ],
      );
      return Reply.data({
        'hunt': _store(saved),
        'problems': const [],
        'warnings': const [],
      });
    }
    if (c.method == 'POST' && path.endsWith('/ready')) {
      return Reply.data(
        _store(Hunt.fromJson(hunt!).copyWith(status: 'ready')),
      );
    }
    if (path.endsWith('/voice')) {
      final id = path.split('/')[3];
      final old = Hunt.fromJson(hunt!);
      if (c.method == 'GET') {
        return Reply.data({'url': '$apiBase/pp/media/token'});
      }
      _store(
        old.copyWith(
          clues: [
            for (final k in old.clues)
              k.id == id ? k.copyWith(hasVoice: c.method == 'POST') : k,
          ],
        ),
      );
      return c.method == 'POST'
          ? Reply.data({'voice_ms': 1500})
          : const Reply(204);
    }
    if (path.startsWith('/pp/media/')) return const Reply(200, <int>[1, 2, 3]);
    return Reply.error(404, 'NOT_FOUND');
  }
}
