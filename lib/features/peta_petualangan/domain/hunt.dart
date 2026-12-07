import 'clue.dart';

export 'clue.dart';

class Checklist {
  final bool reachable;
  final bool noUnsafePlaces;
  final bool doorAdult;
  final bool treatHidden;

  const Checklist({
    this.reachable = false,
    this.noUnsafePlaces = false,
    this.doorAdult = false,
    this.treatHidden = false,
  });

  factory Checklist.fromJson(Map<String, dynamic>? j) => Checklist(
    reachable: j?['reachable'] == true,
    noUnsafePlaces: j?['no_unsafe_places'] == true,
    doorAdult: j?['door_adult'] == true,
    treatHidden: j?['treat_hidden'] == true,
  );

  Map<String, dynamic> toJson() => {
    'reachable': reachable,
    'no_unsafe_places': noUnsafePlaces,
    'door_adult': doorAdult,
    'treat_hidden': treatHidden,
  };

  List<bool> get values => [reachable, noUnsafePlaces, doorAdult, treatHidden];

  bool get complete => values.every((v) => v);

  Checklist toggle(int i) {
    final v = values;
    v[i] = !v[i];
    return Checklist(
      reachable: v[0],
      noUnsafePlaces: v[1],
      doorAdult: v[2],
      treatHidden: v[3],
    );
  }
}

class Hunt {
  final String id;
  final String mapId;
  final String title;
  final String createdBy;
  final String status;
  final Checklist checklist;
  final int mapRev;
  final int rev;
  final List<Clue> clues;
  final String? updatedAt;

  const Hunt({
    required this.id,
    required this.mapId,
    required this.title,
    this.createdBy = 'parent',
    this.status = 'draft',
    this.checklist = const Checklist(),
    this.mapRev = 1,
    this.rev = 1,
    this.clues = const [],
    this.updatedAt,
  });

  factory Hunt.fromJson(Map<String, dynamic> j) => Hunt(
    id: j['id'] as String,
    mapId: j['map_id'] as String,
    title: j['title'] as String? ?? '',
    createdBy: j['created_by'] as String? ?? 'parent',
    status: j['status'] as String? ?? 'draft',
    checklist: Checklist.fromJson(
      (j['checklist'] as Map?)?.cast<String, dynamic>(),
    ),
    mapRev: (j['map_rev'] as num?)?.toInt() ?? 1,
    rev: (j['rev'] as num?)?.toInt() ?? 1,
    clues: [
      for (final c in (j['clues'] as List?) ?? const [])
        Clue.fromJson((c as Map).cast<String, dynamic>()),
    ]..sort((a, b) => a.position.compareTo(b.position)),
    updatedAt: j['updated_at'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'map_id': mapId,
    'title': title,
    'created_by': createdBy,
    'status': status,
    'checklist': checklist.toJson(),
    'map_rev': mapRev,
    'rev': rev,
    'clues': [for (final c in clues) c.toJson()],
    'updated_at': updatedAt,
  };

  Hunt copyWith({
    String? title,
    String? status,
    Checklist? checklist,
    int? mapRev,
    int? rev,
    List<Clue>? clues,
  }) => Hunt(
    id: id,
    mapId: mapId,
    title: title ?? this.title,
    createdBy: createdBy,
    status: status ?? this.status,
    checklist: checklist ?? this.checklist,
    mapRev: mapRev ?? this.mapRev,
    rev: rev ?? this.rev,
    clues: clues ?? this.clues,
    updatedAt: updatedAt,
  );

  bool get isReady => status == 'ready';
}
