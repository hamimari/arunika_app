import 'dart:typed_data';

import '../data/hunt_repository.dart';
import '../data/map_store.dart';
import '../data/pack_cache.dart';
import '../data/pp_models.dart';
import '../data/share_store.dart';
import '../domain/clue.dart';
import '../domain/map_doc.dart';

/// Recorded audio of a clue: a file of an own hunt, or decrypted bytes.
class ClueAudio {
  final String? path;
  final Uint8List? bytes;

  const ClueAudio.file(this.path) : bytes = null;
  const ClueAudio.bytes(this.bytes) : path = null;
}

class PlayClue {
  final int position;
  final bool isTreasure;
  final String layer;
  final int x;
  final int y;

  /// What is shown and read aloud, with the door line.
  final String text;
  final bool crossesDoor;

  /// The component whose picture helps.
  final String? anchorComponent;
  final Future<ClueAudio?> Function() audio;

  const PlayClue({
    required this.position,
    required this.isTreasure,
    required this.layer,
    required this.x,
    required this.y,
    required this.text,
    required this.crossesDoor,
    this.anchorComponent,
    required this.audio,
  });
}

/// A hunt ready to play, own or received.
class PlayHunt {
  /// Key of the saved play state.
  final String key;
  final String? huntId;
  final String? shareId;
  final String title;
  final String? childId;
  final MapDoc doc;
  final PpPack pack;
  final List<PlayClue> clues;

  const PlayHunt({
    required this.key,
    this.huntId,
    this.shareId,
    required this.title,
    this.childId,
    required this.doc,
    required this.pack,
    required this.clues,
  });

  bool get received => shareId != null;
}

/// Loads an own hunt from the phone; null when it cannot be played.
Future<PlayHunt?> loadOwnHunt(
  String huntId, {
  required HuntRepository hunts,
  required MapStore maps,
  required PackCache packs,
  String? childId,
}) async {
  final local = await hunts.get(huntId);
  if (local == null || !local.hunt.isReady || local.hunt.clues.length < 2) {
    return null;
  }
  final map = await maps.get(local.hunt.mapId);
  if (map == null) return null;
  final pack = await packs.current();
  final hunt = local.hunt;
  return PlayHunt(
    key: hunt.id,
    huntId: hunt.id,
    title: hunt.title,
    childId: childId,
    doc: map.doc,
    pack: pack,
    clues: [
      for (final c in hunt.clues)
        PlayClue(
          position: c.position,
          isTreasure: c.isTreasure,
          layer: c.layer,
          x: c.x,
          y: c.y,
          text: clueText(
            body: c.body,
            layer: c.layer,
            crossesDoor: c.crossesDoor,
          ),
          crossesDoor: c.crossesDoor != null,
          anchorComponent: _itemComponent(map.doc, c.layer, c.anchorItem),
          audio: () async {
            final file =
                await hunts.voiceFile(hunt.id, c) ??
                await hunts.riddleFile(hunt.id, c);
            return file == null ? null : ClueAudio.file(file.path);
          },
        ),
    ],
  );
}

String? _itemComponent(MapDoc doc, String layer, String? itemId) {
  for (final i in doc.layer(layer)?.items ?? const <MapItem>[]) {
    if (i.id == itemId) return i.c;
  }
  return null;
}

/// Reads a received snapshot (design D-SHARE) from the encrypted store.
Future<PlayHunt?> loadReceivedHunt(
  String shareId, {
  required ShareStore shares,
  required PackCache packs,
  String? childId,
}) async {
  final stored = await shares.load(shareId);
  if (stored == null) return null;
  var pack = await packs.current();
  try {
    final snapshot = stored.snapshot;
    final map = asJson(snapshot['map']);
    final doc = MapDoc.fromJson({
      'schema': 1,
      'map_id': '',
      'name': map['name'] ?? '',
      'template': '',
      'pack': map['pack'],
      'grid': map['grid'],
      'layers': map['layers'],
      'doors': map['doors'] ?? const <Object>[],
    });
    final unknown = doc.layers.any(
      (l) => l.items.any((i) => !pack.components.containsKey(i.c)),
    );
    if (unknown && await packs.check(needed: true)) {
      pack = await packs.current();
    }
    final clues = asJsonList(snapshot['clues'])
      ..sort((a, b) => (a['position'] as num).compareTo(b['position'] as num));
    if (clues.length < 2) return null;
    return PlayHunt(
      key: ShareStore.playKey(shareId),
      shareId: shareId,
      title: snapshot['title'] as String? ?? 'Harta karun',
      childId: childId,
      doc: doc,
      pack: pack,
      clues: [
        for (final c in clues)
          PlayClue(
            position: (c['position'] as num).toInt(),
            isTreasure: c['is_treasure'] == true,
            layer: c['layer'] as String,
            x: (c['x'] as num).toInt(),
            y: (c['y'] as num).toInt(),
            text: clueText(
              body: c['text'] as String? ?? '',
              layer: c['layer'] as String,
              crossesDoor: c['crosses_door'] as String?,
            ),
            crossesDoor: c['crosses_door'] != null,
            anchorComponent: c['anchor_component'] as String?,
            audio: () async {
              final id = c['id'] as String;
              final bytes =
                  await shares.file(shareId, ShareStore.voiceName(id)) ??
                  await shares.file(shareId, ShareStore.riddleName(id));
              return bytes == null ? null : ClueAudio.bytes(bytes);
            },
          ),
      ],
    );
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}
