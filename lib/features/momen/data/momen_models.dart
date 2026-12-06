import 'dart:convert';

import 'package:arunika_app/features/momen/data/momen_age.dart';

enum MomentTag { milestone, bebas, mpasi, tradisi, bulanan, ukur }

enum MomentSource { manual, gallery, monthly, measurement, milestone, mpasi, tradisi }

enum Reaction { suka, biasa, menolak }

enum AuthorLabel {
  bunda,
  ayah;

  String get display => this == bunda ? 'Bunda' : 'Ayah';
  AuthorLabel get other => this == bunda ? ayah : bunda;
}

T? _enumByName<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

AuthorLabel? authorFrom(Object? v) => _enumByName(AuthorLabel.values, v);

String dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateOnly(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2].substring(0, 2)));
}

/// One file of a moment, as described inside the encrypted body.
class MediaInfo {
  final int n;
  final String kind; // photo | video | voice
  final String name;
  final String? driveFileId;
  final int? w;
  final int? h;
  final int? durationMs;
  final int bytes;
  final String sha256;

  const MediaInfo({
    required this.n,
    required this.kind,
    required this.name,
    this.driveFileId,
    this.w,
    this.h,
    this.durationMs,
    this.bytes = 0,
    this.sha256 = '',
  });

  MediaInfo copyWith({String? driveFileId}) => MediaInfo(
    n: n,
    kind: kind,
    name: name,
    driveFileId: driveFileId ?? this.driveFileId,
    w: w,
    h: h,
    durationMs: durationMs,
    bytes: bytes,
    sha256: sha256,
  );

  factory MediaInfo.fromJson(Map<String, dynamic> j) => MediaInfo(
    n: j['n'] as int,
    kind: j['kind'] as String? ?? 'photo',
    name: j['name'] as String? ?? '',
    driveFileId: j['drive_file_id'] as String?,
    w: j['w'] as int?,
    h: j['h'] as int?,
    durationMs: j['duration_ms'] as int?,
    bytes: j['bytes'] as int? ?? 0,
    sha256: j['sha256'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'n': n,
    'kind': kind,
    'name': name,
    'drive_file_id': driveFileId,
    'w': w,
    'h': h,
    'duration_ms': durationMs,
    'bytes': bytes,
    'sha256': sha256,
  };
}

/// Moment body v1 (design D3). Plain JSON locally, encrypted on the wire.
class MomentBody {
  static const editable = [
    'title',
    'note',
    'milestone_label',
    'event_key',
    'event_name',
    'food',
    'reaction',
    'locked',
    'visible_to_child',
    'sticker',
    'moment_date',
    'cover',
  ];

  String title;
  String note;
  MomentTag tag;
  String source;
  DateTime momentDate;
  String? milestoneLabel;
  String? eventKey;
  String? eventName;
  String? food;
  Reaction? reaction;
  String? measurementId;
  String? sticker;
  int? monthN;
  bool locked;
  bool visibleToChild;
  AuthorLabel authorLabel;
  AuthorLabel? editedByLabel;
  DateTime createdAt;
  int cover;
  List<MediaInfo> media;
  Map<String, String> fieldUpdatedAt;

  MomentBody({
    required this.title,
    this.note = '',
    required this.tag,
    this.source = 'manual',
    required this.momentDate,
    this.milestoneLabel,
    this.eventKey,
    this.eventName,
    this.food,
    this.reaction,
    this.measurementId,
    this.sticker,
    this.monthN,
    this.locked = false,
    this.visibleToChild = true,
    required this.authorLabel,
    this.editedByLabel,
    DateTime? createdAt,
    this.cover = 0,
    List<MediaInfo>? media,
    Map<String, String>? fieldUpdatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       media = media ?? [],
       fieldUpdatedAt = fieldUpdatedAt ?? {};

  /// Sets an editable field and stamps `field_updated_at`.
  void setField(String field, Object? value, {DateTime? at}) {
    switch (field) {
      case 'title':
        title = value as String;
      case 'note':
        note = value as String;
      case 'milestone_label':
        milestoneLabel = value as String?;
      case 'event_key':
        eventKey = value as String?;
      case 'event_name':
        eventName = value as String?;
      case 'food':
        food = value as String?;
      case 'reaction':
        reaction = value as Reaction?;
      case 'locked':
        locked = value as bool;
      case 'visible_to_child':
        visibleToChild = value as bool;
      case 'sticker':
        sticker = value as String?;
      case 'moment_date':
        momentDate = value as DateTime;
      case 'cover':
        cover = value as int;
      default:
        throw ArgumentError('not editable: $field');
    }
    fieldUpdatedAt[field] = (at ?? DateTime.now()).toUtc().toIso8601String();
  }

  Object? field(String name) => switch (name) {
    'title' => title,
    'note' => note,
    'milestone_label' => milestoneLabel,
    'event_key' => eventKey,
    'event_name' => eventName,
    'food' => food,
    'reaction' => reaction,
    'locked' => locked,
    'visible_to_child' => visibleToChild,
    'sticker' => sticker,
    'moment_date' => momentDate,
    'cover' => cover,
    _ => null,
  };

  MomentBody copy() => MomentBody.fromJson(
    jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>,
  );

  factory MomentBody.fromJson(Map<String, dynamic> j) => MomentBody(
    title: j['title'] as String? ?? '',
    note: j['note'] as String? ?? '',
    tag: _enumByName(MomentTag.values, j['tag']) ?? MomentTag.bebas,
    source: j['source'] as String? ?? 'manual',
    momentDate: parseDateOnly(j['moment_date'] as String),
    milestoneLabel: j['milestone_label'] as String?,
    eventKey: j['event_key'] as String?,
    eventName: j['event_name'] as String?,
    food: j['food'] as String?,
    reaction: _enumByName(Reaction.values, j['reaction']),
    measurementId: j['measurement_id'] as String?,
    sticker: j['sticker'] as String?,
    monthN: j['month_n'] as int?,
    locked: j['locked'] as bool? ?? false,
    visibleToChild: j['visible_to_child'] as bool? ?? true,
    authorLabel: authorFrom(j['author_label']) ?? AuthorLabel.bunda,
    editedByLabel: authorFrom(j['edited_by_label']),
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? ''),
    cover: j['cover'] as int? ?? 0,
    media: [
      for (final m in (j['media'] as List? ?? const []))
        MediaInfo.fromJson(m as Map<String, dynamic>),
    ],
    fieldUpdatedAt: {
      for (final e in ((j['field_updated_at'] as Map?) ?? const {}).entries)
        '${e.key}': '${e.value}',
    },
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'title': title,
    'note': note,
    'tag': tag.name,
    'source': source,
    'moment_date': dateOnly(momentDate),
    'milestone_label': milestoneLabel,
    'event_key': eventKey,
    'event_name': eventName,
    'food': food,
    'reaction': reaction?.name,
    'measurement_id': measurementId,
    'sticker': sticker,
    'month_n': monthN,
    'locked': locked,
    'visible_to_child': visibleToChild,
    'author_label': authorLabel.name,
    'edited_by_label': editedByLabel?.name,
    'created_at': createdAt.toUtc().toIso8601String(),
    'cover': cover,
    'media': [for (final m in media) m.toJson()],
    'field_updated_at': fieldUpdatedAt,
  };
}

/// The envelope of a sealed letter, stored in the record ciphertext.
class LetterEnvelope {
  final String title;
  final AuthorLabel authorLabel;
  final DateTime writtenAt;
  final String openRule; // age1 | age5 | age17 | date
  final DateTime openOn;
  final String sealed; // base64 nonce || ct under the letter key

  const LetterEnvelope({
    required this.title,
    required this.authorLabel,
    required this.writtenAt,
    required this.openRule,
    required this.openOn,
    required this.sealed,
  });

  factory LetterEnvelope.fromJson(Map<String, dynamic> j) => LetterEnvelope(
    title: j['title'] as String? ?? '',
    authorLabel: authorFrom(j['author_label']) ?? AuthorLabel.bunda,
    writtenAt: DateTime.tryParse(j['written_at'] as String? ?? '') ?? DateTime.now(),
    openRule: j['open_rule'] as String? ?? 'date',
    openOn: parseDateOnly(j['open_on'] as String),
    sealed: j['sealed'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'title': title,
    'author_label': authorLabel.name,
    'written_at': writtenAt.toUtc().toIso8601String(),
    'open_rule': openRule,
    'open_on': dateOnly(openOn),
    'sealed': sealed,
  };
}

class Moment {
  final String id;
  final String childId;
  final String kind; // moment | letter
  final MomentTag? tag;
  final String? source;
  final DateTime momentDate;
  final MomentBody? body;
  final LetterEnvelope? letter;
  final int version;
  final bool deleted;
  final bool dirty;
  final DateTime updatedAt;

  const Moment({
    required this.id,
    required this.childId,
    this.kind = 'moment',
    this.tag,
    this.source,
    required this.momentDate,
    this.body,
    this.letter,
    this.version = 0,
    this.deleted = false,
    this.dirty = false,
    required this.updatedAt,
  });

  bool get isLetter => kind == 'letter';

  Moment copyWith({
    MomentBody? body,
    LetterEnvelope? letter,
    int? version,
    bool? deleted,
    bool? dirty,
    DateTime? updatedAt,
  }) => Moment(
    id: id,
    childId: childId,
    kind: kind,
    tag: tag,
    source: source,
    momentDate: momentDate,
    body: body ?? this.body,
    letter: letter ?? this.letter,
    version: version ?? this.version,
    deleted: deleted ?? this.deleted,
    dirty: dirty ?? this.dirty,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  String get bodyJson => jsonEncode(isLetter ? letter!.toJson() : body!.toJson());

  Map<String, Object?> toRow() => {
    'id': id,
    'child_id': childId,
    'kind': kind,
    'tag': tag?.name,
    'source': source,
    'moment_date': dateOnly(momentDate),
    'body': bodyJson,
    'version': version,
    'deleted': deleted ? 1 : 0,
    'dirty': dirty ? 1 : 0,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory Moment.fromRow(Map<String, Object?> r) {
    final kind = r['kind'] as String;
    final json = jsonDecode(r['body'] as String) as Map<String, dynamic>;
    return Moment(
      id: r['id'] as String,
      childId: r['child_id'] as String,
      kind: kind,
      tag: _enumByName(MomentTag.values, r['tag']),
      source: r['source'] as String?,
      momentDate: parseDateOnly(r['moment_date'] as String),
      body: kind == 'moment' ? MomentBody.fromJson(json) : null,
      letter: kind == 'letter' ? LetterEnvelope.fromJson(json) : null,
      version: r['version'] as int? ?? 0,
      deleted: (r['deleted'] as int? ?? 0) == 1,
      dirty: (r['dirty'] as int? ?? 0) == 1,
      updatedAt: DateTime.parse(r['updated_at'] as String),
    );
  }

  /// Age label of the moment for a child born on [birth].
  String ageLabel(DateTime birth) => MomenAge.of(birth, momentDate).shortLabel;
}

/// Local state of one media file (the plain description is in the body).
class MomentMedia {
  final String momentId;
  final int n;
  final String kind;
  final String? localPath;
  final String? thumbPath;
  final String? driveFileId;
  final String uploadState; // none | pending | done | failed
  final int bytes;
  final String sha256;
  final int? w;
  final int? h;
  final int? durationMs;

  const MomentMedia({
    required this.momentId,
    required this.n,
    required this.kind,
    this.localPath,
    this.thumbPath,
    this.driveFileId,
    this.uploadState = 'none',
    this.bytes = 0,
    this.sha256 = '',
    this.w,
    this.h,
    this.durationMs,
  });

  String get extension => switch (kind) {
    'video' => 'mp4',
    'voice' => 'm4a',
    _ => 'jpg',
  };

  MediaInfo toInfo() => MediaInfo(
    n: n,
    kind: kind,
    name: '$n.$extension',
    driveFileId: driveFileId,
    w: w,
    h: h,
    durationMs: durationMs,
    bytes: bytes,
    sha256: sha256,
  );

  MomentMedia copyWith({
    String? localPath,
    String? thumbPath,
    String? driveFileId,
    String? uploadState,
  }) => MomentMedia(
    momentId: momentId,
    n: n,
    kind: kind,
    localPath: localPath ?? this.localPath,
    thumbPath: thumbPath ?? this.thumbPath,
    driveFileId: driveFileId ?? this.driveFileId,
    uploadState: uploadState ?? this.uploadState,
    bytes: bytes,
    sha256: sha256,
    w: w,
    h: h,
    durationMs: durationMs,
  );

  Map<String, Object?> toRow() => {
    'moment_id': momentId,
    'n': n,
    'kind': kind,
    'local_path': localPath,
    'thumb_path': thumbPath,
    'drive_file_id': driveFileId,
    'upload_state': uploadState,
    'bytes': bytes,
    'sha256': sha256,
    'w': w,
    'h': h,
    'duration_ms': durationMs,
  };

  factory MomentMedia.fromRow(Map<String, Object?> r) => MomentMedia(
    momentId: r['moment_id'] as String,
    n: r['n'] as int,
    kind: r['kind'] as String,
    localPath: r['local_path'] as String?,
    thumbPath: r['thumb_path'] as String?,
    driveFileId: r['drive_file_id'] as String?,
    uploadState: r['upload_state'] as String? ?? 'none',
    bytes: r['bytes'] as int? ?? 0,
    sha256: r['sha256'] as String? ?? '',
    w: r['w'] as int?,
    h: r['h'] as int?,
    durationMs: r['duration_ms'] as int?,
  );
}

class SyncOp {
  final int id;
  final String op; // put | delete | drive_upload | drive_delete
  final String ref;
  final int attempts;
  final DateTime nextAt;

  const SyncOp(this.id, this.op, this.ref, this.attempts, this.nextAt);
}
