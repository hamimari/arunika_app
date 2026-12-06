import 'package:arunika_app/data/models/response/huruf_response.dart'
    show resolveMediaUrl;
import 'package:equatable/equatable.dart';

/// Safety levels, least to most severe. The order is the one the backend
/// enforces; the app only reads it, and never softens what it is given.
class NatureSafety {
  static const String ok = 'ok';
  static const String care = 'care';
  static const String noTouch = 'no_touch';
  static const String poisonEat = 'poison_eat';

  /// How severe a level is, so a screen can tell which banner to draw.
  static int rank(String level) {
    switch (level) {
      case poisonEat:
        return 3;
      case noTouch:
        return 2;
      case care:
        return 1;
      default:
        return 0;
    }
  }

  /// Whether this level means "call a grown-up": the app shows the first-aid
  /// card and plays the warning before anything else.
  static bool needsGrownUp(String level) => rank(level) >= rank(noTouch);
}

/// The on-device thresholds the backend sets, so they can be tuned from the
/// backoffice without shipping an app. Each falls back to the value the app
/// was tested with.
class NatureDeviceConfig extends Equatable {
  /// A face covering at least this fraction of the photo stops the upload.
  final double faceAreaMin;

  /// Below this Laplacian variance the photo is too soft to identify.
  final double blurVarianceMin;

  /// Below this mean brightness there is not enough light.
  final double brightnessMin;

  /// A label is only trusted above this confidence.
  final double labelConfidence;

  const NatureDeviceConfig({
    this.faceAreaMin = 0.04,
    this.blurVarianceMin = 100,
    this.brightnessMin = 40,
    this.labelConfidence = 0.5,
  });

  factory NatureDeviceConfig.fromJson(Map<String, dynamic> json) =>
      NatureDeviceConfig(
        faceAreaMin: (json['face_area_min'] as num?)?.toDouble() ?? 0.04,
        blurVarianceMin: (json['blur_variance_min'] as num?)?.toDouble() ?? 100,
        brightnessMin: (json['brightness_min'] as num?)?.toDouble() ?? 40,
        labelConfidence: (json['label_confidence'] as num?)?.toDouble() ?? 0.5,
      );

  @override
  List<Object?> get props => [
    faceAreaMin,
    blurVarianceMin,
    brightnessMin,
    labelConfidence,
  ];
}

/// What Tanya Alam may do for this child right now (`GET .../nature/config`).
class NatureConfig extends Equatable {
  /// Whether the feature is on at all (the backoffice kill switch).
  final bool enabled;

  /// Whether this account has an active Akses Premium subscription.
  final bool purchased;

  /// Whether the current terms have been accepted for this account.
  final bool consentAccepted;

  /// The terms version to accept; sent back with the acceptance.
  final String termsVersion;

  /// Photos left today, and the daily limit, in the child's own day
  /// (Asia/Jakarta), so the counter resets when their day does.
  final int remainingToday;
  final int dailyLimit;

  /// How many finds each explorer level takes.
  final List<int> levelThresholds;

  /// The thresholds the on-device checks use.
  final NatureDeviceConfig device;

  const NatureConfig({
    required this.enabled,
    required this.purchased,
    required this.consentAccepted,
    required this.termsVersion,
    required this.remainingToday,
    required this.dailyLimit,
    this.levelThresholds = const [],
    this.device = const NatureDeviceConfig(),
  });

  bool get canCapture =>
      enabled && purchased && consentAccepted && remainingToday > 0;

  factory NatureConfig.fromJson(Map<String, dynamic> json) => NatureConfig(
    enabled: json['enabled'] as bool? ?? false,
    purchased: json['purchased'] as bool? ?? false,
    consentAccepted: json['consent_accepted'] as bool? ?? false,
    termsVersion: json['terms_version'] as String? ?? '',
    remainingToday: (json['remaining_today'] as num?)?.toInt() ?? 0,
    dailyLimit: (json['daily_limit'] as num?)?.toInt() ?? 0,
    levelThresholds: ((json['level_thresholds'] as List<dynamic>?) ?? const [])
        .map((v) => (v as num).toInt())
        .toList(),
    device: NatureDeviceConfig.fromJson(
      (json['device'] as Map<String, dynamic>?) ?? const {},
    ),
  );

  NatureConfig copyWith({bool? consentAccepted, int? remainingToday}) =>
      NatureConfig(
        enabled: enabled,
        purchased: purchased,
        consentAccepted: consentAccepted ?? this.consentAccepted,
        termsVersion: termsVersion,
        remainingToday: remainingToday ?? this.remainingToday,
        dailyLimit: dailyLimit,
        levelThresholds: levelThresholds,
        device: device,
      );

  @override
  List<Object?> get props => [
    enabled,
    purchased,
    consentAccepted,
    termsVersion,
    remainingToday,
    dailyLimit,
    levelThresholds,
    device,
  ];
}

/// One line the child hears, with the recording that reads it.
///
/// [audioUrl] is empty when the recording is missing or no longer matches the
/// text; the backend leaves it out in that case, and the app then shows no
/// play button rather than reading words nobody recorded.
class NatureClip extends Equatable {
  final String text;
  final String audioUrl;

  const NatureClip({required this.text, this.audioUrl = ''});

  bool get playable => audioUrl.isNotEmpty;

  factory NatureClip.fromJson(Map<String, dynamic> json) => NatureClip(
    text: json['text'] as String? ?? '',
    audioUrl: resolveMediaUrl(json['audio_url']),
  );

  @override
  List<Object?> get props => [text, audioUrl];
}

/// The safety part of an answer: read first, before the name.
class NatureSafetyMessage extends Equatable {
  final String level;
  final String message;
  final String audioUrl;

  /// Written for the parent, not read to the child.
  final String firstAid;

  const NatureSafetyMessage({
    required this.level,
    required this.message,
    this.audioUrl = '',
    this.firstAid = '',
  });

  bool get needsGrownUp => NatureSafety.needsGrownUp(level);

  factory NatureSafetyMessage.fromJson(Map<String, dynamic> json) =>
      NatureSafetyMessage(
        level: json['level'] as String? ?? NatureSafety.care,
        message: json['message'] as String? ?? '',
        audioUrl: resolveMediaUrl(json['audio_url']),
        firstAid: json['first_aid'] as String? ?? '',
      );

  @override
  List<Object?> get props => [level, message, audioUrl, firstAid];
}

/// One of the other things it could be ("Bukan ini?").
class NatureOption extends Equatable {
  final String speciesId;
  final String name;

  const NatureOption({required this.speciesId, required this.name});

  factory NatureOption.fromJson(Map<String, dynamic> json) => NatureOption(
    speciesId: json['species_id'] as String? ?? '',
    name: json['name'] as String? ?? '',
  );

  @override
  List<Object?> get props => [speciesId, name];
}

/// The answer a child sees. Every word in it comes from the reviewed library
/// or a reviewed group template: no provider wording reaches this class.
class NatureAnswer extends Equatable {
  final String identificationId;
  final String band;
  final String contentSource;
  final String group;
  final String? speciesId;
  final String? arCardId;
  final String name;
  final String nameAudioUrl;
  final List<NatureClip> facts;
  final String talkPrompt;
  final NatureSafetyMessage safety;
  final List<NatureOption> options;

  /// Whether to show "Identifikasi tumbuhan oleh Pl@ntNet", which the licence
  /// asks for whenever their answer was used.
  final bool plantNetCredit;

  /// Photos left today, as the identify answer reported it. The app shows
  /// this rather than counting down itself, because the backend's day is the
  /// one that matters.
  final int remainingToday;

  /// True when every provider failed: the quota was refunded and the child is
  /// asked to try again.
  final bool retry;

  const NatureAnswer({
    required this.identificationId,
    required this.band,
    required this.contentSource,
    required this.group,
    required this.name,
    required this.safety,
    this.speciesId,
    this.arCardId,
    this.nameAudioUrl = '',
    this.facts = const [],
    this.talkPrompt = '',
    this.options = const [],
    this.plantNetCredit = false,
    this.remainingToday = 0,
    this.retry = false,
  });

  /// A low-confidence answer the child is asked about rather than told.
  bool get asksChild => options.isNotEmpty;

  /// Whether this answer can go in the journal: only a named species can.
  bool get canSave => speciesId != null && speciesId!.isNotEmpty;

  /// Reads either shape: the identify result (`identification_id`, `answer`,
  /// `remaining_today`) or a pick result (`answer` alone), in which case
  /// [identificationId] is carried in from the identification being picked.
  factory NatureAnswer.fromJson(
    Map<String, dynamic> json, {
    String? identificationId,
  }) {
    final answer = (json['answer'] as Map<String, dynamic>?) ?? json;
    return NatureAnswer(
      identificationId:
          json['identification_id'] as String? ?? identificationId ?? '',
      band: answer['band'] as String? ?? '',
      contentSource: answer['content_source'] as String? ?? 'template',
      group: answer['group'] as String? ?? '',
      speciesId: answer['species_id'] as String?,
      arCardId: answer['ar_card_id'] as String?,
      name: answer['name'] as String? ?? '',
      nameAudioUrl: resolveMediaUrl(answer['name_audio_url']),
      facts: ((answer['facts'] as List<dynamic>?) ?? const [])
          .map((f) => NatureClip.fromJson(f as Map<String, dynamic>))
          .toList(),
      talkPrompt: answer['talk_prompt'] as String? ?? '',
      safety: NatureSafetyMessage.fromJson(
        (answer['safety'] as Map<String, dynamic>?) ?? const {},
      ),
      options: ((answer['options'] as List<dynamic>?) ?? const [])
          .map((o) => NatureOption.fromJson(o as Map<String, dynamic>))
          .toList(),
      plantNetCredit: answer['plantnet_credit'] as bool? ?? false,
      remainingToday: (json['remaining_today'] as num?)?.toInt() ?? 0,
      retry: json['retry'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
    identificationId,
    band,
    contentSource,
    group,
    speciesId,
    arCardId,
    name,
    nameAudioUrl,
    facts,
    talkPrompt,
    safety,
    options,
    plantNetCredit,
    remainingToday,
    retry,
  ];
}

/// One entry of the nature journal.
class NatureJournalEntry extends Equatable {
  final String id;
  final String speciesId;
  final String name;
  final String group;
  final String safetyLevel;

  /// Whether this species also exists as a Kartu Koleksi card.
  final bool hasCard;
  final String placeLabel;
  final int timesFound;
  final DateTime firstFoundAt;
  final DateTime lastFoundAt;

  /// True for an entry saved on the device that has not reached the backend
  /// yet, so the journal can show it straight away.
  final bool pendingSync;

  const NatureJournalEntry({
    required this.id,
    required this.speciesId,
    required this.name,
    required this.group,
    required this.safetyLevel,
    required this.firstFoundAt,
    required this.lastFoundAt,
    this.hasCard = false,
    this.placeLabel = '',
    this.timesFound = 1,
    this.pendingSync = false,
  });

  factory NatureJournalEntry.fromJson(Map<String, dynamic> json) =>
      NatureJournalEntry(
        id: json['id'] as String? ?? '',
        speciesId: json['species_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        group: json['group'] as String? ?? '',
        safetyLevel: json['safety_level'] as String? ?? NatureSafety.care,
        hasCard: json['has_card'] as bool? ?? false,
        placeLabel: json['place_label'] as String? ?? '',
        timesFound: (json['times_found'] as num?)?.toInt() ?? 1,
        firstFoundAt:
            DateTime.tryParse(json['first_found_at'] as String? ?? '') ??
            DateTime.now(),
        lastFoundAt:
            DateTime.tryParse(json['last_found_at'] as String? ?? '') ??
            DateTime.now(),
      );

  @override
  List<Object?> get props => [
    id,
    speciesId,
    name,
    group,
    safetyLevel,
    hasCard,
    placeLabel,
    timesFound,
    firstFoundAt,
    lastFoundAt,
    pendingSync,
  ];
}

/// A badge the child has earned, or is working towards.
class NatureBadge extends Equatable {
  final String id;
  final String code;
  final String title;
  final String description;
  final String imageUrl;

  const NatureBadge({
    required this.id,
    required this.code,
    required this.title,
    this.description = '',
    this.imageUrl = '',
  });

  factory NatureBadge.fromJson(Map<String, dynamic> json) => NatureBadge(
    id: json['id'] as String? ?? '',
    code: json['code'] as String? ?? '',
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    imageUrl: resolveMediaUrl(json['image_url']),
  );

  @override
  List<Object?> get props => [id, code, title, description, imageUrl];
}

/// A weekly mission and how far the child has got with it.
class NatureMission extends Equatable {
  final String id;
  final String code;
  final String title;
  final int progress;
  final int target;
  final bool completed;
  final bool claimed;
  final String stickerCode;

  const NatureMission({
    required this.id,
    required this.code,
    required this.title,
    this.progress = 0,
    this.target = 1,
    this.completed = false,
    this.claimed = false,
    this.stickerCode = '',
  });

  bool get claimable => completed && !claimed;

  factory NatureMission.fromJson(Map<String, dynamic> json) => NatureMission(
    id: json['mission_id'] as String? ?? json['id'] as String? ?? '',
    code: json['code'] as String? ?? '',
    title: json['title'] as String? ?? '',
    progress: (json['progress'] as num?)?.toInt() ?? 0,
    target: (json['count'] as num?)?.toInt() ?? 1,
    completed: json['completed'] as bool? ?? false,
    claimed: json['claimed'] as bool? ?? false,
    stickerCode: json['sticker_code'] as String? ?? '',
  );

  @override
  List<Object?> get props => [
    id,
    code,
    title,
    progress,
    target,
    completed,
    claimed,
    stickerCode,
  ];
}

/// The journal screen's whole state: entries, level, badges and missions.
class NatureJournal extends Equatable {
  final List<NatureJournalEntry> entries;
  final int level;
  final int found;
  final int nextLevelAt;
  final List<NatureBadge> badges;
  final List<NatureMission> missions;

  const NatureJournal({
    this.entries = const [],
    this.level = 0,
    this.found = 0,
    this.nextLevelAt = 0,
    this.badges = const [],
    this.missions = const [],
  });

  factory NatureJournal.fromJson(Map<String, dynamic> json) => NatureJournal(
    entries: ((json['entries'] as List<dynamic>?) ?? const [])
        .map((e) => NatureJournalEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    level: (json['level'] as num?)?.toInt() ?? 0,
    found: (json['species_count'] as num?)?.toInt() ?? 0,
    // Null at the top level: there is nothing more to reach.
    nextLevelAt: (json['next_level_at'] as num?)?.toInt() ?? 0,
    badges: ((json['badges'] as List<dynamic>?) ?? const [])
        .map((b) => NatureBadge.fromJson(b as Map<String, dynamic>))
        .toList(),
    missions: ((json['missions'] as List<dynamic>?) ?? const [])
        .map((m) => NatureMission.fromJson(m as Map<String, dynamic>))
        .toList(),
  );

  @override
  List<Object?> get props => [
    entries,
    level,
    found,
    nextLevelAt,
    badges,
    missions,
  ];
}

/// The Kartu Koleksi card a saved species matches, when there is one.
///
/// It carries no price and no buy button, ever: the journal celebrates that
/// the child met the real thing, and that is all.
class NatureCardMatch extends Equatable {
  final String arCardId;
  final String title;
  final bool owned;

  /// True the first time this child finds that card in the wild.
  final bool newFind;

  const NatureCardMatch({
    required this.arCardId,
    required this.title,
    this.owned = false,
    this.newFind = false,
  });

  factory NatureCardMatch.fromJson(Map<String, dynamic> json) =>
      NatureCardMatch(
        arCardId: json['ar_card_id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        owned: json['owned'] as bool? ?? false,
        newFind: json['new_find'] as bool? ?? false,
      );

  @override
  List<Object?> get props => [arCardId, title, owned, newFind];
}

/// What a journal save gave back: the entry, and anything to celebrate.
class NatureSaveResult extends Equatable {
  final NatureJournalEntry? entry;

  /// Set when this find took the child to a new level.
  final int? levelUp;
  final List<NatureBadge> newBadges;
  final List<NatureMission> missionUpdates;
  final NatureCardMatch? cardMatch;

  const NatureSaveResult({
    this.entry,
    this.levelUp,
    this.newBadges = const [],
    this.missionUpdates = const [],
    this.cardMatch,
  });

  factory NatureSaveResult.fromJson(
    Map<String, dynamic> json,
  ) => NatureSaveResult(
    entry: json['entry'] == null
        ? null
        : NatureJournalEntry.fromJson(json['entry'] as Map<String, dynamic>),
    levelUp: json['level_up'] == null
        ? null
        : ((json['level_up'] as Map<String, dynamic>)['level'] as num?)
              ?.toInt(),
    newBadges: ((json['new_badges'] as List<dynamic>?) ?? const [])
        .map((b) => NatureBadge.fromJson(b as Map<String, dynamic>))
        .toList(),
    missionUpdates: ((json['mission_updates'] as List<dynamic>?) ?? const [])
        .map((m) => NatureMission.fromJson(m as Map<String, dynamic>))
        .toList(),
    cardMatch: json['card_match'] == null
        ? null
        : NatureCardMatch.fromJson(json['card_match'] as Map<String, dynamic>),
  );

  @override
  List<Object?> get props => [
    entry,
    levelUp,
    newBadges,
    missionUpdates,
    cardMatch,
  ];
}
