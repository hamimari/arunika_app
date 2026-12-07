import 'clue_filter.dart';
import 'component.dart';
import 'hunt.dart';
import 'map_doc.dart';
import 'raster.dart';

export 'hunt.dart';

enum ValidationMode { save, ready }

class HuntProblem {
  final String code;
  final int? position;

  /// Component, room or door id, never free text.
  final String? detail;

  const HuntProblem(this.code, {this.position, this.detail});

  factory HuntProblem.fromJson(Map<String, dynamic> j) => HuntProblem(
    j['code'] as String,
    position: (j['position'] as num?)?.toInt(),
    detail: (j['detail'] as String?)?.isEmpty == true
        ? null
        : j['detail'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'position': position,
    'detail': detail,
  };

  @override
  String toString() => '$code@$position($detail)';
}

class HuntWarning {
  final String code;
  final int position;
  final List<String> reasons;

  const HuntWarning(this.code, this.position, [this.reasons = const []]);

  factory HuntWarning.fromJson(Map<String, dynamic> j) => HuntWarning(
    j['code'] as String,
    (j['position'] as num).toInt(),
    ((j['reasons'] as List?) ?? const []).cast<String>(),
  );
}

class NormalizedClue {
  final int position;
  final String? anchorItem;
  final String? roomId;
  final String? crossesDoor;

  const NormalizedClue(
    this.position, {
    this.anchorItem,
    this.roomId,
    this.crossesDoor,
  });
}

class HuntValidation {
  final List<HuntProblem> problems;
  final List<HuntWarning> warnings;
  final List<NormalizedClue> clues;

  const HuntValidation(this.problems, this.warnings, this.clues);
}

/// Dart port of `petualangan.Validate` (design D-VAL R1–R12, W1–W2, N1–N3).
/// The server stays the source of truth; this is for instant feedback.
class HuntValidator {
  static const unsafeRoomKinds = {
    'dapur',
    'kamar_mandi',
    'toilet',
    'garasi',
    'balkon',
    'tangga',
  };
  static const unsafeRoomWords = [
    'dapur',
    'kamar mandi',
    'wc',
    'toilet',
    'garasi',
    'balkon',
    'tangga',
  ];

  static HuntValidation validate({
    required MapDoc doc,
    required List<Clue> clues,
    required Checklist checklist,
    required PackMeta pack,
    required int maxClues,
    required ValidationMode mode,
    ClueFilter? filter,
  }) {
    final sorted = [...clues]..sort((a, b) => a.position.compareTo(b.position));
    final problems = <HuntProblem>[];
    for (var i = 0; i < sorted.length; i++) {
      if (sorted[i].position != i + 1) {
        return const HuntValidation(
          [HuntProblem('BAD_POSITIONS')],
          [],
          [],
        );
      }
    }
    final n = sorted.length;
    final treasures = sorted.where((c) => c.isTreasure).toList();
    if (treasures.length != 1) {
      problems.add(const HuntProblem('TREASURE_COUNT'));
    } else if (treasures.single.position != n) {
      problems.add(
        HuntProblem('TREASURE_NOT_LAST', position: treasures.single.position),
      );
    }
    final riddles = n - 1;
    if (riddles < 2) {
      problems.add(const HuntProblem('TOO_FEW_CLUES'));
    } else if (riddles > 10) {
      problems.add(const HuntProblem('TOO_MANY_CLUES'));
    } else if (riddles > maxClues) {
      problems.add(const HuntProblem('PREMIUM_REQUIRED'));
    }
    if (doc.twoLayers && doc.doors.isEmpty) {
      problems.add(const HuntProblem('MAP_NEEDS_DOOR'));
    }

    final warnings = <HuntWarning>[];
    final normalized = <NormalizedClue>[];
    final seen = <String>{};
    Clue? previous;
    for (final c in sorted) {
      void add(String code, [String? detail]) => problems.add(
        HuntProblem(code, position: c.position, detail: detail),
      );

      if (c.kind != 'riddle') add('KIND_NOT_AVAILABLE');

      final layer = doc.layer(c.layer);
      var placed = true;
      if (layer == null) {
        add('UNKNOWN_LAYER');
        placed = false;
      } else if (c.x < 0 || c.y < 0 || c.x >= doc.cols || c.y >= doc.rows) {
        add('OUT_OF_BOUNDS');
        placed = false;
      }

      String? door;
      if (previous != null &&
          previous.layer != c.layer &&
          layer != null &&
          doc.layer(previous.layer) != null) {
        for (final d in doc.doors) {
          if (d.joins(previous.layer, c.layer)) {
            door = d.id;
            break;
          }
        }
        if (door == null) add('NO_DOOR');
      }

      String? anchor;
      String? roomId;
      if (placed) {
        final blocked = blockingAt(layer!, pack, c.x, c.y);
        if (blocked != null) add('BLOCKED_CELL', blocked);
        final unsafe = unsafeNear(layer, pack, c.x, c.y);
        if (unsafe != null) add('UNSAFE_NEAR', unsafe);
        final room = unsafeRoomAt(layer, c.x, c.y);
        if (room != null) add('UNSAFE_ROOM', room.id);
        anchor = anchorFor(layer, pack, c.x, c.y)?.id;
        for (final r in layer.rooms) {
          if (r.contains(c.x, c.y)) {
            roomId = r.id;
            break;
          }
        }
      }

      if (!seen.add('${c.layer}:${c.x}:${c.y}')) add('DUPLICATE_CELL');
      if ((c.text ?? '').trim().isEmpty &&
          (c.riddleId ?? '').trim().isEmpty &&
          !c.hasVoice) {
        add('EMPTY_CLUE');
      }
      if (filter != null && (c.text ?? '').isNotEmpty) {
        final reasons = filter.check(c.text!);
        if (reasons.isNotEmpty) {
          warnings.add(HuntWarning('TEXT_FLAGGED', c.position, reasons));
        }
      }
      if (c.needsMove) {
        warnings.add(HuntWarning('PIN_NEEDS_MOVE', c.position));
      }
      normalized.add(
        NormalizedClue(
          c.position,
          anchorItem: anchor,
          roomId: roomId,
          crossesDoor: door,
        ),
      );
      previous = c;
    }

    if (mode == ValidationMode.ready && !checklist.complete) {
      problems.add(const HuntProblem('CHECKLIST_INCOMPLETE'));
    }

    problems.sort((a, b) {
      final byPosition = (a.position ?? 0).compareTo(b.position ?? 0);
      return byPosition != 0 ? byPosition : a.code.compareTo(b.code);
    });
    warnings.sort((a, b) {
      final byPosition = a.position.compareTo(b.position);
      return byPosition != 0 ? byPosition : a.code.compareTo(b.code);
    });
    return HuntValidation(problems, warnings, normalized);
  }

  /// R7: the blocking component covering the cell.
  static String? blockingAt(MapLayer layer, PackMeta pack, int x, int y) {
    for (final item in layer.items) {
      final meta = pack[item.c];
      if (meta != null &&
          meta.blocking &&
          Footprint.of(item, meta).contains(x, y)) {
        return item.c;
      }
    }
    return null;
  }

  /// R8: the first unsafe component (items, then paths) within one cell.
  static String? unsafeNear(MapLayer layer, PackMeta pack, int x, int y) {
    for (final item in layer.items) {
      final meta = pack[item.c];
      if (meta != null &&
          meta.unsafe &&
          Footprint.of(item, meta).distance(x, y) <= 1) {
        return item.c;
      }
    }
    for (final path in layer.paths) {
      final meta = pack[path.c];
      if (meta == null || !meta.unsafe) continue;
      for (final cell in pathCells(path.pts)) {
        if (chebyshev(x, y, cell.x, cell.y) <= 1) return path.c;
      }
    }
    return null;
  }

  /// R9: an unsafe room (by kind or by name) containing the cell.
  static MapRoom? unsafeRoomAt(MapLayer layer, int x, int y) {
    if (layer.id != 'dalam') return null;
    for (final r in layer.rooms) {
      if (r.contains(x, y) && isUnsafeRoom(r)) return r;
    }
    return null;
  }

  static bool isUnsafeRoom(MapRoom r) {
    if (unsafeRoomKinds.contains(r.kind)) return true;
    final name = ' ${ClueFilter.normalise(r.name)} ';
    return unsafeRoomWords.any((w) => name.contains(' $w '));
  }

  /// N1: the nearest safe, non-path item within two cells.
  static MapItem? anchorFor(MapLayer layer, PackMeta pack, int x, int y) {
    MapItem? best;
    var bestDistance = 3;
    var bestArea = 0;
    for (final item in layer.items) {
      final meta = pack[item.c];
      if (meta == null || meta.unsafe || meta.isPath) continue;
      final foot = Footprint.of(item, meta);
      final d = foot.distance(x, y);
      if (d > 2) continue;
      final better =
          best == null ||
          d < bestDistance ||
          (d == bestDistance &&
              (foot.area < bestArea ||
                  (foot.area == bestArea && item.id.compareTo(best.id) < 0)));
      if (better) {
        best = item;
        bestDistance = d;
        bestArea = foot.area;
      }
    }
    return best;
  }
}
