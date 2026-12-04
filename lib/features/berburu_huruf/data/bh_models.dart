import 'package:equatable/equatable.dart';

List<String> _strings(Object? v) =>
    (v as List<dynamic>? ?? const []).map((e) => '$e').toList();

/// One word of the closed bank, as the device pack carries it.
class BhWord extends Equatable {
  final int id;
  final String letter;
  final String word;
  final List<String> syllables;
  final String english;
  final List<String> modelLabels;
  final bool unsafe;
  final String imageUrl;
  final String wordAudio;
  final String syllablesAudio;
  final String englishAudio;

  const BhWord({
    required this.id,
    required this.letter,
    required this.word,
    this.syllables = const [],
    this.english = '',
    this.modelLabels = const [],
    this.unsafe = false,
    this.imageUrl = '',
    this.wordAudio = '',
    this.syllablesAudio = '',
    this.englishAudio = '',
  });

  /// "gelas" -> "Gelas".
  String get title =>
      word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}';

  factory BhWord.fromJson(Map<String, dynamic> j) {
    final audio = j['audio'] as Map<String, dynamic>? ?? const {};
    return BhWord(
      id: (j['id'] as num).toInt(),
      letter: j['letter'] as String? ?? '',
      word: j['word'] as String? ?? '',
      syllables: _strings(j['syllables']),
      english: j['english'] as String? ?? '',
      modelLabels: _strings(j['model_labels']),
      unsafe: j['unsafe'] as bool? ?? false,
      imageUrl: j['image_url'] as String? ?? '',
      wordAudio: audio['word'] as String? ?? '',
      syllablesAudio: audio['syllables'] as String? ?? '',
      englishAudio: audio['en'] as String? ?? '',
    );
  }

  @override
  List<Object?> get props => [id, letter, word, unsafe];
}

class BhPack {
  final int version;
  final double deviceThreshold;
  final List<BhWord> words;

  const BhPack({
    this.version = 0,
    this.deviceThreshold = 0.8,
    this.words = const [],
  });

  factory BhPack.fromJson(Map<String, dynamic> j) => BhPack(
    version: (j['version'] as num?)?.toInt() ?? 0,
    deviceThreshold: (j['device_threshold'] as num?)?.toDouble() ?? 0.8,
    words: [
      for (final w in j['words'] as List<dynamic>? ?? const [])
        BhWord.fromJson(w as Map<String, dynamic>),
    ],
  );

  BhWord? byId(int id) {
    for (final w in words) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Safe words of [letter].
  List<BhWord> forLetter(String letter) =>
      words.where((w) => w.letter == letter && !w.unsafe).toList();

  /// Letters that have at least one safe word.
  List<String> get letters =>
      (words.where((w) => !w.unsafe).map((w) => w.letter).toSet().toList())
        ..sort();
}

class BhQuota {
  final bool premium;

  /// Free hunts left today; -1 means unlimited.
  final int remaining;
  final String offlineToken;
  final String offlineTokenDay;

  const BhQuota({
    this.premium = false,
    this.remaining = 1,
    this.offlineToken = '',
    this.offlineTokenDay = '',
  });

  factory BhQuota.fromJson(Map<String, dynamic> j) => BhQuota(
    premium: j['premium'] as bool? ?? false,
    remaining: (j['remaining'] as num?)?.toInt() ?? 0,
    offlineToken: j['offline_token'] as String? ?? '',
    offlineTokenDay: j['offline_token_day'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'premium': premium,
    'remaining': remaining,
    'offline_token': offlineToken,
    'offline_token_day': offlineTokenDay,
  };
}

class BhHunt extends Equatable {
  final String id;
  final String letter;
  final int level;
  final String? syllable;
  final bool offline;

  const BhHunt({
    required this.id,
    required this.letter,
    this.level = 1,
    this.syllable,
    this.offline = false,
  });

  factory BhHunt.fromJson(Map<String, dynamic> j) => BhHunt(
    id: j['id'] as String,
    letter: j['letter'] as String,
    level: (j['level'] as num?)?.toInt() ?? 1,
    syllable: j['syllable'] as String?,
  );

  @override
  List<Object?> get props => [id, letter, level, syllable, offline];
}

/// One Kamus Rumahku entry. [photoPath] exists only on this device.
class BhKamusEntry extends Equatable {
  final int wordId;
  final String word;
  final String letter;
  final List<String> syllables;
  final String english;
  final DateTime firstAt;
  final int count;
  final String? photoPath;

  const BhKamusEntry({
    required this.wordId,
    required this.word,
    required this.letter,
    this.syllables = const [],
    this.english = '',
    required this.firstAt,
    this.count = 1,
    this.photoPath,
  });

  factory BhKamusEntry.fromJson(Map<String, dynamic> j) => BhKamusEntry(
    wordId: (j['word_id'] as num).toInt(),
    word: j['word'] as String? ?? '',
    letter: j['letter'] as String? ?? '',
    syllables: _strings(j['syllables']),
    english: j['english'] as String? ?? '',
    firstAt:
        DateTime.tryParse(j['first_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    count: (j['count'] as num?)?.toInt() ?? 1,
    photoPath: j['photo_path'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'word_id': wordId,
    'word': word,
    'letter': letter,
    'syllables': syllables,
    'english': english,
    'first_at': firstAt.toUtc().toIso8601String(),
    'count': count,
    if (photoPath != null) 'photo_path': photoPath,
  };

  BhKamusEntry copyWith({int? count, String? photoPath, DateTime? firstAt}) =>
      BhKamusEntry(
        wordId: wordId,
        word: word,
        letter: letter,
        syllables: syllables,
        english: english,
        firstAt: firstAt ?? this.firstAt,
        count: count ?? this.count,
        photoPath: photoPath ?? this.photoPath,
      );

  @override
  List<Object?> get props => [wordId, count, photoPath];
}

class BhReportLetter {
  final String letter;
  final String mastery;
  final int found;
  final int built;
  final List<String> words;
  final Map<String, int> confusions;

  const BhReportLetter({
    required this.letter,
    this.mastery = 'belum',
    this.found = 0,
    this.built = 0,
    this.words = const [],
    this.confusions = const {},
  });

  factory BhReportLetter.fromJson(Map<String, dynamic> j) => BhReportLetter(
    letter: j['letter'] as String,
    mastery: j['mastery'] as String? ?? 'belum',
    found: (j['found'] as num?)?.toInt() ?? 0,
    built: (j['built'] as num?)?.toInt() ?? 0,
    words: _strings(j['words']),
    confusions: {
      for (final e
          in (j['confusions'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: (e.value as num).toInt(),
    },
  );
}

class BhReport {
  final String from;
  final String to;
  final bool full;
  final int found;
  final int lettersKnown;
  final int built;
  final List<BhReportLetter> letters;
  final List<({String key, String status, int progress})> goals;
  final ({String letter, String confusedWith, List<String> words})? suggestion;

  const BhReport({
    this.from = '',
    this.to = '',
    this.full = false,
    this.found = 0,
    this.lettersKnown = 0,
    this.built = 0,
    this.letters = const [],
    this.goals = const [],
    this.suggestion,
  });

  factory BhReport.fromJson(Map<String, dynamic> j) {
    final s = j['suggestion'] as Map<String, dynamic>?;
    return BhReport(
      from: j['from'] as String? ?? '',
      to: j['to'] as String? ?? '',
      full: j['full'] as bool? ?? false,
      found: (j['found'] as num?)?.toInt() ?? 0,
      lettersKnown: (j['letters_known'] as num?)?.toInt() ?? 0,
      built: (j['built'] as num?)?.toInt() ?? 0,
      letters: [
        for (final l in j['letters'] as List<dynamic>? ?? const [])
          BhReportLetter.fromJson(l as Map<String, dynamic>),
      ],
      goals: [
        for (final g in j['goals'] as List<dynamic>? ?? const [])
          (
            key: (g as Map<String, dynamic>)['key'] as String,
            status: g['status'] as String,
            progress: (g['progress'] as num?)?.toInt() ?? 0,
          ),
      ],
      suggestion: s == null
          ? null
          : (
              letter: s['letter'] as String,
              confusedWith: s['confused_with'] as String,
              words: _strings(s['words']),
            ),
    );
  }
}
