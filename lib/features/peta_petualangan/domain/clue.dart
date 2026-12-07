/// One clue pin of a hunt (api-contract "Clue (in)" and "Clue (out)").
class Clue {
  final String id;
  final int position;
  final bool isTreasure;
  final String kind;
  final String layer;
  final int x;
  final int y;
  final String? riddleId;
  final String? text;

  // Server computed; ignored on input.
  final String? anchorItem;
  final String? roomId;
  final String? crossesDoor;
  final bool needsMove;
  final bool hasVoice;
  final int? voiceMs;
  final int voiceVersion;
  final String? riddleText;
  final String? riddleAudioUrl;

  const Clue({
    required this.id,
    required this.position,
    this.isTreasure = false,
    this.kind = 'riddle',
    required this.layer,
    required this.x,
    required this.y,
    this.riddleId,
    this.text,
    this.anchorItem,
    this.roomId,
    this.crossesDoor,
    this.needsMove = false,
    this.hasVoice = false,
    this.voiceMs,
    this.voiceVersion = 0,
    this.riddleText,
    this.riddleAudioUrl,
  });

  factory Clue.fromJson(Map<String, dynamic> j) => Clue(
    id: j['id'] as String? ?? '',
    position: (j['position'] as num).toInt(),
    isTreasure: j['is_treasure'] == true,
    kind: j['kind'] as String? ?? 'riddle',
    layer: j['layer'] as String,
    x: (j['x'] as num).toInt(),
    y: (j['y'] as num).toInt(),
    riddleId: j['riddle_id'] as String?,
    text: j['text'] as String?,
    anchorItem: j['anchor_item'] as String?,
    roomId: j['room_id'] as String?,
    crossesDoor: j['crosses_door'] as String?,
    needsMove: j['needs_move'] == true,
    hasVoice: j['has_voice'] == true,
    voiceMs: (j['voice_ms'] as num?)?.toInt(),
    voiceVersion: (j['voice_version'] as num?)?.toInt() ?? 0,
    riddleText: j['riddle_text'] as String?,
    riddleAudioUrl: j['riddle_audio_url'] as String?,
  );

  /// The fields a client may send; the server refuses unknown ones.
  Map<String, dynamic> toInputJson() => {
    'id': id,
    'position': position,
    'is_treasure': isTreasure,
    'kind': kind,
    'layer': layer,
    'x': x,
    'y': y,
    'riddle_id': riddleId,
    'text': text,
  };

  Map<String, dynamic> toJson() => {
    ...toInputJson(),
    'anchor_item': anchorItem,
    'room_id': roomId,
    'crosses_door': crossesDoor,
    'needs_move': needsMove,
    'has_voice': hasVoice,
    'voice_ms': voiceMs,
    'voice_version': voiceVersion,
    'riddle_text': riddleText,
    'riddle_audio_url': riddleAudioUrl,
  };

  Clue copyWith({
    int? position,
    bool? isTreasure,
    String? layer,
    int? x,
    int? y,
    String? riddleId,
    String? text,
    String? riddleText,
    String? riddleAudioUrl,
    bool clearRiddle = false,
    bool clearText = false,
    String? anchorItem,
    String? roomId,
    String? crossesDoor,
    bool setNormalized = false,
    bool? needsMove,
    bool? hasVoice,
    int? voiceMs,
  }) => Clue(
    id: id,
    position: position ?? this.position,
    isTreasure: isTreasure ?? this.isTreasure,
    kind: kind,
    layer: layer ?? this.layer,
    x: x ?? this.x,
    y: y ?? this.y,
    riddleId: clearRiddle ? null : (riddleId ?? this.riddleId),
    text: clearText ? null : (text ?? this.text),
    anchorItem: setNormalized ? anchorItem : (anchorItem ?? this.anchorItem),
    roomId: setNormalized ? roomId : (roomId ?? this.roomId),
    crossesDoor: setNormalized
        ? crossesDoor
        : (crossesDoor ?? this.crossesDoor),
    needsMove: needsMove ?? this.needsMove,
    hasVoice: hasVoice ?? this.hasVoice,
    voiceMs: voiceMs ?? this.voiceMs,
    voiceVersion: voiceVersion,
    riddleText: clearRiddle ? null : (riddleText ?? this.riddleText),
    riddleAudioUrl: clearRiddle
        ? null
        : (riddleAudioUrl ?? this.riddleAudioUrl),
  );

  /// What the family reads or hears, without the door line.
  String get body {
    final own = (text ?? '').trim();
    return own.isNotEmpty ? own : (riddleText ?? '').trim();
  }
}

/// The door line of design D-VAL N4, prefixed when the clue crosses a door and
/// the text does not already start with "Sekarang".
String clueText({
  required String body,
  required String layer,
  required String? crossesDoor,
}) {
  if (crossesDoor == null || body.startsWith('Sekarang')) return body;
  final line = layer == 'luar'
      ? 'Sekarang keluar lewat pintu depan!'
      : 'Sekarang masuk ke dalam rumah!';
  return body.isEmpty ? line : '$line $body';
}
