import 'dart:math';

import 'component.dart';
import 'hunt_validator.dart';
import 'map_doc.dart';
import 'raster.dart';

class IdeaStep {
  final String componentId;
  final String layer;

  const IdeaStep(this.componentId, this.layer);

  factory IdeaStep.fromJson(Map<String, dynamic> j) =>
      IdeaStep(j['component_id'] as String, j['layer'] as String);
}

/// R3.9: one pin per step next to the step's component, treasure last. Steps
/// whose component is not on the map (or has no safe cell) are skipped.
List<Clue> applyIdea({
  required MapDoc doc,
  required PackMeta pack,
  required List<IdeaStep> steps,
  required String Function() newId,
}) {
  final out = <Clue>[];
  for (final step in steps) {
    final layer = doc.layer(step.layer);
    if (layer == null) continue;
    final item = layer.items.where((i) => i.c == step.componentId).firstOrNull;
    if (item == null) continue;
    final cell = _cellNear(doc, layer, pack, item, out);
    if (cell == null) continue;
    out.add(
      Clue(
        id: newId(),
        position: out.length + 1,
        layer: step.layer,
        x: cell.x,
        y: cell.y,
      ),
    );
  }
  if (out.isNotEmpty) {
    out[out.length - 1] = out.last.copyWith(isTreasure: true);
  }
  return out;
}

Point<int>? _cellNear(
  MapDoc doc,
  MapLayer layer,
  PackMeta pack,
  MapItem item,
  List<Clue> placed,
) {
  final foot = Footprint.of(item, pack[item.c]);
  for (var ring = 1; ring <= 2; ring++) {
    for (var y = foot.y - ring; y <= foot.y + foot.h - 1 + ring; y++) {
      for (var x = foot.x - ring; x <= foot.x + foot.w - 1 + ring; x++) {
        if (foot.distance(x, y) != ring) continue;
        if (x < 0 || y < 0 || x >= doc.cols || y >= doc.rows) continue;
        if (HuntValidator.blockingAt(layer, pack, x, y) != null ||
            HuntValidator.unsafeNear(layer, pack, x, y) != null ||
            HuntValidator.unsafeRoomAt(layer, x, y) != null ||
            placed.any((c) => c.layer == layer.id && c.x == x && c.y == y)) {
          continue;
        }
        return Point(x, y);
      }
    }
  }
  return null;
}
