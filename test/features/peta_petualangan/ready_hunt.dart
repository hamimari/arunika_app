import 'package:arunika_app/features/peta_petualangan/domain/hunt.dart';

import 'fakes.dart';

/// Three riddle clues and the treasure on the "Rumah + halaman" template:
/// two inside, then out through the front door.
Hunt readyHunt({String status = 'ready'}) {
  final doc = templateDoc('rumah_halaman');
  final bed = doc.layer('dalam')!.items.firstWhere((i) => i.c == 'kasur');
  return Hunt(
    id: huntId,
    mapId: mapId,
    title: 'Harta Karun di Rumah',
    status: status,
    rev: 4,
    clues: [
      Clue(
        id: uuid(1),
        position: 1,
        layer: 'dalam',
        x: 2,
        y: 1,
        text: 'Tempat kamu tidur',
        anchorItem: bed.id,
      ),
      Clue(
        id: uuid(2),
        position: 2,
        layer: 'dalam',
        x: 2,
        y: 14,
        text: 'Dekat tempat duduk',
      ),
      Clue(
        id: uuid(3),
        position: 3,
        layer: 'luar',
        x: 2,
        y: 15,
        text: 'Cari yang harum',
        crossesDoor: 'door_front',
      ),
      Clue(
        id: uuid(4),
        position: 4,
        isTreasure: true,
        layer: 'luar',
        x: 4,
        y: 15,
        text: 'Hartanya di sini',
      ),
    ],
  );
}

/// The snapshot a guest receives for [readyHunt].
Map<String, dynamic> snapshotOf(Hunt hunt) {
  final doc = templateDoc('rumah_halaman').toJson();
  return {
    'schema': 1,
    'title': hunt.title,
    'from': 'teman',
    'map': {
      'name': 'Peta dari teman',
      'pack': doc['pack'],
      'grid': doc['grid'],
      'layers': doc['layers'],
      'doors': doc['doors'],
    },
    'clues': [
      for (final c in hunt.clues)
        {
          'id': c.id,
          'position': c.position,
          'is_treasure': c.isTreasure,
          'layer': c.layer,
          'x': c.x,
          'y': c.y,
          'text': c.text,
          'crosses_door': c.crossesDoor,
          'anchor_component': c.position == 1 ? 'kasur' : null,
        },
    ],
  };
}
