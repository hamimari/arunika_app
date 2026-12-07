import '../domain/idea_apply.dart';
import '../domain/map_doc.dart';

typedef Json = Map<String, dynamic>;

Json asJson(Object? v) => (v as Map).cast<String, dynamic>();

List<Json> asJsonList(Object? v) => [
  for (final e in (v as List?) ?? const []) asJson(e),
];

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;

class PpPackInfo {
  final int version;
  final String url;
  final String sha256;
  final int sizeBytes;

  const PpPackInfo({
    required this.version,
    required this.url,
    required this.sha256,
    required this.sizeBytes,
  });

  factory PpPackInfo.fromJson(Json j) => PpPackInfo(
    version: (j['version'] as num).toInt(),
    url: j['url'] as String,
    sha256: j['sha256'] as String,
    sizeBytes: (j['size_bytes'] as num).toInt(),
  );
}

class PpTemplate {
  final String id;
  final String name;
  final String description;
  final List<String> layers;
  final bool premium;
  final bool locked;

  /// The document to start from; comes from the pack manifest.
  final Json? doc;

  const PpTemplate({
    required this.id,
    required this.name,
    this.description = '',
    required this.layers,
    this.premium = false,
    this.locked = false,
    this.doc,
  });

  factory PpTemplate.fromJson(Json j) => PpTemplate(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    description: j['description'] as String? ?? '',
    layers: ((j['layers'] as List?) ?? const []).cast<String>(),
    premium: j['premium'] == true,
    locked: j['locked'] == true,
    doc: j['doc'] is Map ? asJson(j['doc']) : null,
  );
}

class PpIdea {
  final String id;
  final String name;
  final List<IdeaStep> steps;
  final bool locked;

  const PpIdea({
    required this.id,
    required this.name,
    required this.steps,
    this.locked = false,
  });

  factory PpIdea.fromJson(Json j) => PpIdea(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    steps: [for (final s in asJsonList(j['steps'])) IdeaStep.fromJson(s)],
    locked: j['locked'] == true,
  );
}

class PpRiddle {
  final String id;
  final String componentId;
  final String text;
  final String? audioUrl;

  const PpRiddle({
    required this.id,
    required this.componentId,
    required this.text,
    this.audioUrl,
  });

  factory PpRiddle.fromJson(Json j) => PpRiddle(
    id: j['id'] as String,
    componentId: j['component_id'] as String? ?? '',
    text: j['text'] as String? ?? '',
    audioUrl: j['audio_url'] as String?,
  );
}

class PpMapSummary {
  final String id;
  final String name;
  final int rev;

  const PpMapSummary({required this.id, required this.name, required this.rev});

  factory PpMapSummary.fromJson(Json j) => PpMapSummary(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    rev: (j['rev'] as num).toInt(),
  );
}

class PpMapList {
  final List<PpMapSummary> maps;
  final List<String> deleted;

  const PpMapList(this.maps, [this.deleted = const []]);
}

class PpRemoteMap {
  final String id;
  final int rev;
  final MapDoc doc;

  const PpRemoteMap({required this.id, required this.rev, required this.doc});

  factory PpRemoteMap.fromJson(Json j) => PpRemoteMap(
    id: j['id'] as String,
    rev: (j['rev'] as num).toInt(),
    doc: MapDoc.fromJson(asJson(j['doc'])),
  );
}

class PpTrophy {
  final String playId;
  final String title;
  final DateTime finishedAt;
  final int? number;

  const PpTrophy({
    required this.playId,
    required this.title,
    required this.finishedAt,
    this.number,
  });

  factory PpTrophy.fromJson(Json j) => PpTrophy(
    playId: j['play_id'] as String,
    title: j['title'] as String? ?? '',
    finishedAt: _time(j['finished_at']) ?? DateTime.now(),
    number: (j['number'] as num?)?.toInt(),
  );

  Json toJson() => {
    'play_id': playId,
    'title': title,
    'finished_at': finishedAt.toUtc().toIso8601String(),
    'number': number,
  };
}

class PpMember {
  final String id;
  final String label;
  final String status;
  final int plays;

  const PpMember({
    required this.id,
    required this.label,
    required this.status,
    this.plays = 0,
  });

  factory PpMember.fromJson(Json j) => PpMember(
    id: j['id'] as String,
    label: j['label'] as String? ?? '',
    status: j['status'] as String? ?? '',
    plays: (j['plays'] as num?)?.toInt() ?? 0,
  );
}

class PpShareOwner {
  final String id;
  final String huntId;
  final String status;
  final String? code;
  final DateTime? codeExpiresAt;
  final DateTime? accessUntil;
  final int openHolds;
  final List<PpMember> members;

  /// Active, but guests cannot play it for now.
  final bool paused;

  const PpShareOwner({
    required this.id,
    required this.huntId,
    required this.status,
    this.code,
    this.codeExpiresAt,
    this.accessUntil,
    this.openHolds = 0,
    this.members = const [],
    this.paused = false,
  });

  factory PpShareOwner.fromJson(Json j) => PpShareOwner(
    id: j['id'] as String,
    huntId: j['hunt_id'] as String? ?? '',
    status: j['status'] as String? ?? '',
    code: j['code'] as String?,
    codeExpiresAt: _time(j['code_expires_at']),
    accessUntil: _time(j['access_until']),
    openHolds: (j['open_holds'] as num?)?.toInt() ?? 0,
    members: [for (final m in asJsonList(j['members'])) PpMember.fromJson(m)],
    paused: j['paused'] == true,
  );

  bool get live => status == 'active' || status == 'pending_review';

  /// Ended without ever being active: nobody reviewed it within 7 days.
  bool get neverReviewed => status == 'ended' && accessUntil == null;
}

class PpPreview {
  final String title;
  final String from;
  final int clueCount;
  final String mapName;

  const PpPreview({
    required this.title,
    this.from = 'teman',
    this.clueCount = 0,
    this.mapName = '',
  });

  factory PpPreview.fromJson(Json j) => PpPreview(
    title: j['title'] as String? ?? '',
    from: j['from'] as String? ?? 'teman',
    clueCount: (j['clue_count'] as num?)?.toInt() ?? 0,
    mapName: j['map_name'] as String? ?? '',
  );

  Json toJson() => {
    'title': title,
    'from': from,
    'clue_count': clueCount,
    'map_name': mapName,
  };
}

class PpShareGuest {
  final String shareId;
  final String memberId;
  final String status;
  final PpPreview preview;
  final DateTime? accessUntil;

  /// The owner is changing the hunt: no snapshot, no offline copy.
  final bool paused;

  const PpShareGuest({
    required this.shareId,
    required this.memberId,
    required this.status,
    required this.preview,
    this.accessUntil,
    this.paused = false,
  });

  /// May be kept on this phone and played.
  bool get playable => status == 'approved' && !paused;

  factory PpShareGuest.fromJson(Json j) => PpShareGuest(
    shareId: j['share_id'] as String,
    memberId: j['member_id'] as String? ?? '',
    status: j['status'] as String? ?? '',
    preview: PpPreview.fromJson(
      j['preview'] is Map ? asJson(j['preview']) : const <String, dynamic>{},
    ),
    accessUntil: _time(j['access_until']),
    paused: j['paused'] == true,
  );
}

class PpFamilyLink {
  final String id;
  final String label;

  const PpFamilyLink(this.id, this.label);

  factory PpFamilyLink.fromJson(Json j) =>
      PpFamilyLink(j['id'] as String, j['label'] as String? ?? '');
}

class PpLookup {
  final String lookupToken;
  final PpPreview preview;

  const PpLookup(this.lookupToken, this.preview);
}

final _bidi = RegExp('[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]');

/// The server refuses direction controls in names another family reads; they
/// are invisible, so they are removed rather than shown as an error.
String stripBidi(String text) => text.replaceAll(_bidi, '');

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Guards every server id before it becomes part of a file path or URL.
String checkId(String id) {
  if (!_uuid.hasMatch(id)) throw FormatException('bad id');
  return id;
}

bool isUuid(String id) => _uuid.hasMatch(id);
