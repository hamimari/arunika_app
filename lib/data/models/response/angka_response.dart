import 'package:arunika_app/core/angka/question_generator.dart';
import 'package:arunika_app/data/models/response/huruf_response.dart';
import 'package:equatable/equatable.dart';

int _int(Object? v, [int fallback = 0]) => (v as num?)?.toInt() ?? fallback;

/// A Kenal Angka tile (`GET /learn/angka/manifest`). [tracingMinAge] is
/// set when the number can be traced (a two-digit one from its digits).
class AngkaManifestNumber extends Equatable {
  final int value;
  final String name;
  final bool isFree;
  final bool locked;
  final int? tracingMinAge;

  const AngkaManifestNumber({
    required this.value,
    this.name = '',
    this.isFree = false,
    this.locked = false,
    this.tracingMinAge,
  });

  factory AngkaManifestNumber.fromJson(Map<String, dynamic> json) =>
      AngkaManifestNumber(
        value: _int(json['value']),
        name: json['name'] as String? ?? '',
        isFree: json['is_free'] as bool? ?? false,
        locked: json['locked'] as bool? ?? false,
        tracingMinAge: ((json['tracing'] as Map?)?['min_age'] as num?)?.toInt(),
      );

  bool get traceable => tracingMinAge != null;

  @override
  List<Object?> get props => [value, name, isFree, locked, tracingMinAge];
}

/// Answer methods: Pilih dari 3 angka, or the number pad.
class AngkaAnswerMode {
  static const pick3 = 'pick3';
  static const pad = 'pad';
}

/// One way a level differs from the level before it: the count range, the
/// layout, the answer method or whether other objects are mixed in.
class AngkaLevelChange extends Equatable {
  static const range = 'range';
  static const layout = 'layout';
  static const answerMode = 'answer_mode';
  static const distractors = 'distractors';

  final String field;

  /// The new value: a layout or answer method name, "min–max" for a range,
  /// or "true"/"false" for distractors.
  final String to;

  /// The new range's top, for a range change.
  final int? toMax;

  const AngkaLevelChange({required this.field, required this.to, this.toMax});

  factory AngkaLevelChange.fromJson(Map<String, dynamic> json) {
    final to = json['to'];
    if (to is Map) {
      return AngkaLevelChange(
        field: json['field'] as String? ?? '',
        to: '${_int(to['min'], 1)}–${_int(to['max'], 1)}',
        toMax: _int(to['max'], 1),
      );
    }
    return AngkaLevelChange(field: json['field'] as String? ?? '', to: '$to');
  }

  @override
  List<Object?> get props => [field, to, toMax];
}

/// A Hitung Benda level row. [prerequisiteId] is the level that must be
/// completed first (the previous one the account can play), or null when the
/// level is open by its age. [number] is its place in the ladder
/// ("Level 5"); [age] its recommended age group (3–6, 6 meaning "6 and up");
/// [changes] what it adds to the level before it.
class AngkaManifestLevel extends Equatable {
  final String id;
  final String name;
  final int number;
  final int age;
  final int min;
  final int max;
  final int questionCount;
  final String answerMode;
  final String layout;
  final bool distractors;
  final List<AngkaLevelChange> changes;
  final String? prerequisiteId;
  final bool isFree;
  final bool locked;
  final int version;

  const AngkaManifestLevel({
    required this.id,
    required this.name,
    this.number = 0,
    this.age = 3,
    this.min = 1,
    this.max = 5,
    this.questionCount = 10,
    this.answerMode = AngkaAnswerMode.pad,
    this.layout = AngkaGenerator.layoutScatter,
    this.distractors = false,
    this.changes = const [],
    this.prerequisiteId,
    this.isFree = false,
    this.locked = false,
    this.version = 1,
  });

  factory AngkaManifestLevel.fromJson(Map<String, dynamic> json) {
    final range = json['range'] as Map<String, dynamic>? ?? const {};
    return AngkaManifestLevel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      number: _int(json['number']),
      age: _int(json['age'], 3),
      min: _int(range['min'], 1),
      max: _int(range['max'], 1),
      questionCount: _int(json['question_count'], 10),
      answerMode: json['answer_mode'] as String? ?? AngkaAnswerMode.pad,
      layout: AngkaGenerator.normalizeLayout(
        json['layout'] as String? ?? AngkaGenerator.layoutScatter,
      ),
      distractors: json['distractors'] as bool? ?? false,
      changes: [
        for (final c in (json['changes'] as List? ?? const []))
          AngkaLevelChange.fromJson(c as Map<String, dynamic>),
      ],
      prerequisiteId: json['prerequisite_id'] as String?,
      isFree: json['is_free'] as bool? ?? false,
      locked: json['locked'] as bool? ?? false,
      version: _int(json['version'], 1),
    );
  }

  /// "1–10", the range badge.
  String get rangeLabel => '$min–$max';

  bool get pick3 => answerMode == AngkaAnswerMode.pick3;

  @override
  List<Object?> get props => [
    id,
    name,
    number,
    age,
    min,
    max,
    questionCount,
    answerMode,
    layout,
    distractors,
    changes,
    prerequisiteId,
    isFree,
    locked,
    version,
  ];
}

/// A Hitung Benda age group with visible levels ("Usia 4 tahun").
/// [rangeMax] is the highest count its levels ask.
class AngkaAgeGroup extends Equatable {
  final int age;
  final int levelCount;
  final int rangeMax;

  const AngkaAgeGroup({
    required this.age,
    this.levelCount = 0,
    this.rangeMax = 0,
  });

  factory AngkaAgeGroup.fromJson(Map<String, dynamic> json) => AngkaAgeGroup(
    age: _int(json['age'], 3),
    levelCount: _int(json['level_count']),
    rangeMax: _int(json['range_max']),
  );

  @override
  List<Object?> get props => [age, levelCount, rangeMax];
}

class AngkaManifest extends Equatable {
  final bool premium;

  /// The child's starting age group and its first level.
  final int startAge;
  final String? startLevelId;
  final List<AngkaAgeGroup> ageGroups;
  final List<AngkaManifestNumber> numbers;
  final List<AngkaManifestLevel> levels;

  /// The child's age (null when unknown) and the digits already traced.
  final int? childAge;
  final List<int> tracingDone;

  const AngkaManifest({
    required this.premium,
    this.startAge = 3,
    this.startLevelId,
    this.ageGroups = const [],
    this.numbers = const [],
    this.levels = const [],
    this.childAge,
    this.tracingDone = const [],
  });

  AngkaManifest withTracingDone(List<int> done) => AngkaManifest(
    premium: premium,
    startAge: startAge,
    startLevelId: startLevelId,
    ageGroups: ageGroups,
    numbers: numbers,
    levels: levels,
    childAge: childAge,
    tracingDone: done,
  );

  factory AngkaManifest.fromJson(Map<String, dynamic> json) => AngkaManifest(
    premium: json['premium'] as bool? ?? false,
    startAge: _int(json['start_age'], 3),
    startLevelId: json['start_level_id'] as String?,
    childAge: (json['child_age'] as num?)?.toInt(),
    tracingDone: [
      for (final d in (json['tracing_done'] as List? ?? const [])) _int(d),
    ],
    ageGroups: [
      for (final g in (json['age_groups'] as List? ?? const []))
        AngkaAgeGroup.fromJson(g as Map<String, dynamic>),
    ],
    numbers: [
      for (final n in (json['numbers'] as List? ?? const []))
        AngkaManifestNumber.fromJson(n as Map<String, dynamic>),
    ],
    levels: [
      for (final l in (json['levels'] as List? ?? const []))
        AngkaManifestLevel.fromJson(l as Map<String, dynamic>),
    ],
  );

  @override
  List<Object?> get props => [
    premium,
    startAge,
    startLevelId,
    ageGroups,
    numbers,
    levels,
    childAge,
    tracingDone,
  ];
}

/// A library object ("apel") with its media resolved.
class AngkaObject extends Equatable {
  final String id;
  final String name;
  final String questionText;
  final String imageUrl;
  final String questionAudioUrl;

  const AngkaObject({
    required this.id,
    required this.name,
    this.questionText = '',
    this.imageUrl = '',
    this.questionAudioUrl = '',
  });

  factory AngkaObject.fromJson(Map<String, dynamic> json) => AngkaObject(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    questionText: json['question_text'] as String? ?? '',
    imageUrl: resolveMediaUrl(json['image_url']),
    questionAudioUrl: resolveMediaUrl(json['question_audio_url']),
  );

  @override
  List<Object?> get props => [id, name, questionText, imageUrl];
}

/// The published audio of each number, for counting aloud.
Map<int, String> _countAudio(Object? json) => {
  for (final e in (json as Map<String, dynamic>? ?? const {}).entries)
    int.parse(e.key): resolveMediaUrl(e.value),
};

List<HurufStroke> _strokes(Object? json) => [
  for (final s in (json as List? ?? const []))
    HurufStroke.fromJson(s as Map<String, dynamic>),
];

/// A number's tracing guide and settings. Never scored. [parts] is set for
/// 10: trace 1, then 0.
class AngkaTebalkan extends Equatable {
  final List<HurufStroke> strokes;
  final List<(int, List<HurufStroke>)> parts;
  final String tolerance;
  final bool mirrorOk;
  final bool enforceDirection;
  final int minAge;
  final String title;
  final String wrongDirection;
  final String body;

  const AngkaTebalkan({
    this.strokes = const [],
    this.parts = const [],
    this.tolerance = 'loose',
    this.mirrorOk = true,
    this.enforceDirection = false,
    this.minAge = 4,
    this.title = 'Rapi sekali!',
    this.wrongDirection = 'Hampir! Yuk mulai dari titik 1 di atas.',
    this.body = '',
  });

  factory AngkaTebalkan.fromJson(Map<String, dynamic> json) {
    final f = json['feedback'] as Map<String, dynamic>? ?? const {};
    return AngkaTebalkan(
      strokes: _strokes(json['strokes']),
      parts: [
        for (final p in (json['parts'] as List? ?? const []))
          (_int((p as Map)['digit']), _strokes(p['strokes'])),
      ],
      tolerance: json['tolerance'] as String? ?? 'loose',
      mirrorOk: json['mirror_ok'] as bool? ?? true,
      enforceDirection: json['enforce_direction'] as bool? ?? false,
      minAge: _int(json['min_age'], 4),
      title: f['title'] as String? ?? 'Rapi sekali!',
      wrongDirection:
          f['wrong_direction'] as String? ??
          'Hampir! Yuk mulai dari titik 1 di atas.',
      body: f['body'] as String? ?? '',
    );
  }

  @override
  List<Object?> get props => [
    strokes,
    parts,
    tolerance,
    mirrorOk,
    enforceDirection,
    minAge,
    title,
    wrongDirection,
    body,
  ];
}

/// A Kenal Angka card (`GET /learn/angka/numbers/:value`).
class AngkaNumberCard extends Equatable {
  final int value;
  final String name;
  final String audioUrl;
  final AngkaObject? object;
  final Map<int, String> countAudio;
  final AngkaTebalkan? tebalkan;

  const AngkaNumberCard({
    required this.value,
    required this.name,
    this.audioUrl = '',
    this.object,
    this.countAudio = const {},
    this.tebalkan,
  });

  factory AngkaNumberCard.fromJson(Map<String, dynamic> json) =>
      AngkaNumberCard(
        value: _int(json['value']),
        name: json['name'] as String? ?? '',
        audioUrl: resolveMediaUrl(json['audio_url']),
        object: json['object'] == null
            ? null
            : AngkaObject.fromJson(json['object'] as Map<String, dynamic>),
        countAudio: _countAudio(json['count_audio']),
        tebalkan: json['tebalkan'] == null
            ? null
            : AngkaTebalkan.fromJson(json['tebalkan'] as Map<String, dynamic>),
      );

  @override
  List<Object?> get props => [
    value,
    name,
    audioUrl,
    object,
    countAudio,
    tebalkan,
  ];
}

/// A level version's settings, as a session plays them.
class AngkaLevelContent extends Equatable {
  final String name;
  final int age;
  final int min;
  final int max;
  final int questionCount;
  final String answerMode;
  final String layout;
  final bool distractorsEnabled;
  final int distractorMin;
  final int distractorMax;
  final int reviewCount;
  final int reviewMin;
  final int reviewMax;
  final bool easyFirst;
  final bool weakWeighting;

  /// Wrong tries before the answer is shown; 0 (v1 content) means never.
  final int maxWrongTries;
  final int threeStars;
  final int twoStars;
  final String successTitle;
  final String retryTitle;
  final String hint;

  const AngkaLevelContent({
    required this.name,
    this.age = 3,
    this.min = 1,
    this.max = 5,
    this.questionCount = 10,
    this.answerMode = AngkaAnswerMode.pad,
    this.layout = AngkaGenerator.layoutScatter,
    this.distractorsEnabled = false,
    this.distractorMin = 0,
    this.distractorMax = 0,
    this.reviewCount = 0,
    this.reviewMin = 0,
    this.reviewMax = 0,
    this.easyFirst = false,
    this.weakWeighting = false,
    this.maxWrongTries = 0,
    this.threeStars = 9,
    this.twoStars = 7,
    this.successTitle = 'Hebat! Benar!',
    this.retryTitle = 'Hampir benar!',
    this.hint = '',
  });

  factory AngkaLevelContent.fromJson(Map<String, dynamic> json) {
    final range = json['range'] as Map<String, dynamic>? ?? const {};
    final stars = json['stars'] as Map<String, dynamic>? ?? const {};
    final feedback = json['feedback'] as Map<String, dynamic>? ?? const {};
    final dist = json['distractors'] as Map<String, dynamic>? ?? const {};
    final review = json['review'] as Map<String, dynamic>? ?? const {};
    return AngkaLevelContent(
      name: json['name'] as String? ?? '',
      age: _int(json['age'], 3),
      min: _int(range['min'], 1),
      max: _int(range['max'], 1),
      questionCount: _int(json['question_count'], 10),
      answerMode: json['answer_mode'] as String? ?? AngkaAnswerMode.pad,
      layout: AngkaGenerator.normalizeLayout(
        json['layout'] as String? ?? AngkaGenerator.layoutScatter,
      ),
      distractorsEnabled: dist['enabled'] as bool? ?? false,
      distractorMin: _int(dist['min']),
      distractorMax: _int(dist['max']),
      reviewCount: _int(review['count']),
      reviewMin: _int(review['min']),
      reviewMax: _int(review['max']),
      easyFirst: json['easy_first'] as bool? ?? false,
      weakWeighting: json['weak_weighting'] as bool? ?? false,
      maxWrongTries: _int(json['max_wrong_tries']),
      threeStars: _int(stars['three'], 9),
      twoStars: _int(stars['two'], 7),
      successTitle: feedback['success'] as String? ?? '',
      retryTitle: feedback['retry'] as String? ?? '',
      hint: feedback['hint'] as String? ?? '',
    );
  }

  /// Stars for [firstCorrect] first-try correct answers (provisional until
  /// the server's complete answers).
  int starsFor(int firstCorrect) {
    if (firstCorrect >= threeStars) return 3;
    if (firstCorrect >= twoStars) return 2;
    return 1;
  }

  bool get pick3 => answerMode == AngkaAnswerMode.pick3;

  /// Whether [tries] finish a question with [count] pictures: a right
  /// answer, or out of tries.
  bool finished(int count, List<int> tries) =>
      tries.contains(count) ||
      (maxWrongTries > 0 && tries.length >= maxWrongTries);

  @override
  List<Object?> get props => [
    name,
    age,
    min,
    max,
    questionCount,
    answerMode,
    layout,
    distractorsEnabled,
    distractorMin,
    distractorMax,
    reviewCount,
    reviewMin,
    reviewMax,
    easyFirst,
    weakWeighting,
    maxWrongTries,
    threeStars,
    twoStars,
    successTitle,
    retryTitle,
    hint,
  ];
}

/// Every try on one question (1-based [q]).
class AngkaAnswer extends Equatable {
  final int q;
  final List<int> tries;

  const AngkaAnswer(this.q, this.tries);

  factory AngkaAnswer.fromJson(Map<String, dynamic> json) => AngkaAnswer(
    _int(json['q']),
    [for (final t in (json['tries'] as List? ?? const [])) _int(t)],
  );

  @override
  List<Object?> get props => [q, tries];
}

/// A started or resumed session, pinned to the version it began on
/// (`POST /children/:childId/angka/sessions`).
class AngkaSession extends Equatable {
  final String id;
  final String levelId;
  final int levelVersion;
  final int seed;
  final List<String> objectIds;
  final List<String> distractorIds;
  final List<int> weakCounts;
  final List<AngkaAnswer> answers;
  final AngkaLevelContent content;
  final Map<String, AngkaObject> objects;
  final Map<int, String> countAudio;

  const AngkaSession({
    required this.id,
    required this.levelId,
    required this.levelVersion,
    required this.seed,
    required this.objectIds,
    required this.content,
    this.distractorIds = const [],
    this.weakCounts = const [],
    this.answers = const [],
    this.objects = const {},
    this.countAudio = const {},
  });

  factory AngkaSession.fromJson(Map<String, dynamic> json) => AngkaSession(
    id: json['session_id'] as String,
    levelId: json['level_id'] as String,
    levelVersion: _int(json['level_version'], 1),
    seed: _int(json['seed']),
    objectIds: [
      for (final o in (json['object_ids'] as List? ?? const [])) '$o',
    ],
    distractorIds: [
      for (final o in (json['distractor_ids'] as List? ?? const [])) '$o',
    ],
    weakCounts: [
      for (final w in (json['weak_counts'] as List? ?? const [])) _int(w),
    ],
    answers: [
      for (final a in (json['answers'] as List? ?? const []))
        AngkaAnswer.fromJson(a as Map<String, dynamic>),
    ],
    content: AngkaLevelContent.fromJson(
      json['content'] as Map<String, dynamic>? ?? const {},
    ),
    objects: {
      for (final o in (json['objects'] as List? ?? const []))
        (o as Map<String, dynamic>)['id'] as String: AngkaObject.fromJson(o),
    },
    countAudio: _countAudio(json['count_audio']),
  );

  /// The session's questions, regenerated exactly as the server does.
  List<AngkaQuestion> questions() {
    final mixed =
        content.layout == AngkaGenerator.layoutMixed &&
        content.distractorsEnabled;
    return AngkaGenerator.generate(
      min: content.min,
      max: content.max,
      count: content.questionCount,
      objectIds: objectIds,
      layout: content.layout,
      seed: seed,
      distractorIds: mixed ? distractorIds : const [],
      distractorMin: mixed ? content.distractorMin : 0,
      distractorMax: mixed ? content.distractorMax : 0,
      reviewCount: content.reviewCount,
      reviewMin: content.reviewMin,
      reviewMax: content.reviewMax,
      easyFirst: content.easyFirst,
      weak: content.weakWeighting ? weakCounts : const [],
    );
  }

  @override
  List<Object?> get props => [id, levelVersion, seed, answers];
}

/// The server's scoring of a finished session.
class AngkaCompleteResult extends Equatable {
  final int stars;
  final int firstCorrect;
  final int bestStars;
  final List<String> unlockedLevelIds;

  /// The age group finished, set the first time finishing this level opens
  /// the next group.
  final int? ageGroupCompleted;

  const AngkaCompleteResult({
    required this.stars,
    required this.firstCorrect,
    required this.bestStars,
    this.unlockedLevelIds = const [],
    this.ageGroupCompleted,
  });

  factory AngkaCompleteResult.fromJson(Map<String, dynamic> json) =>
      AngkaCompleteResult(
        stars: _int(json['stars'], 1),
        firstCorrect: _int(json['first_correct']),
        bestStars: _int(json['best_stars']),
        unlockedLevelIds: [
          for (final id in (json['unlocked_level_ids'] as List? ?? const []))
            '$id',
        ],
        ageGroupCompleted: (json['age_group_completed'] as num?)?.toInt(),
      );

  @override
  List<Object?> get props => [
    stars,
    firstCorrect,
    bestStars,
    unlockedLevelIds,
    ageGroupCompleted,
  ];
}

/// One level's progress (`GET /children/:childId/angka/progress`).
class AngkaLevelProgress extends Equatable {
  final String levelId;
  final int bestStars;
  final bool completed;

  /// The in-progress session: its id, answered and total questions.
  final String? sessionId;
  final int answered;
  final int questionCount;
  final DateTime? updatedAt;

  const AngkaLevelProgress({
    required this.levelId,
    this.bestStars = 0,
    this.completed = false,
    this.sessionId,
    this.answered = 0,
    this.questionCount = 0,
    this.updatedAt,
  });

  factory AngkaLevelProgress.fromJson(Map<String, dynamic> json) {
    final cur = json['current_session'] as Map<String, dynamic>?;
    return AngkaLevelProgress(
      levelId: json['level_id'] as String,
      bestStars: _int(json['best_stars']),
      completed: json['completed'] as bool? ?? false,
      sessionId: cur?['id'] as String?,
      answered: _int(cur?['answered']),
      questionCount: _int(cur?['question_count']),
      updatedAt: DateTime.tryParse(cur?['updated_at'] as String? ?? ''),
    );
  }

  bool get inProgress => sessionId != null;

  @override
  List<Object?> get props => [
    levelId,
    bestStars,
    completed,
    sessionId,
    answered,
    questionCount,
    updatedAt,
  ];
}

/// First-try accuracy on one count; [pct] is null with no answers.
class AngkaCountAccuracy extends Equatable {
  final int count;
  final int attempts;
  final int? pct;

  const AngkaCountAccuracy(this.count, this.attempts, this.pct);

  @override
  List<Object?> get props => [count, attempts, pct];
}

/// First-try accuracy for one answer method, with its level numbers.
class AngkaModeAccuracy extends Equatable {
  final String mode;
  final int attempts;
  final int? pct;
  final List<int> levels;

  const AngkaModeAccuracy(this.mode, this.attempts, this.pct, this.levels);

  @override
  List<Object?> get props => [mode, attempts, pct, levels];
}

/// Laporan Angka (`/children/:childId/angka/report`): the current age
/// group, the current level's number, and the counts its levels span.
class AngkaReport extends Equatable {
  final int age;
  final int level;
  final int min;
  final int max;
  final int levelsDone;
  final int levelsTotal;
  final int stars;
  final int starsMax;
  final int daysPlayedWeek;
  final List<AngkaCountAccuracy> perCount;
  final List<AngkaModeAccuracy> perMode;
  final List<int> tracingDone;

  const AngkaReport({
    required this.age,
    this.level = 0,
    this.min = 1,
    this.max = 5,
    this.levelsDone = 0,
    this.levelsTotal = 0,
    this.stars = 0,
    this.starsMax = 0,
    this.daysPlayedWeek = 0,
    this.perCount = const [],
    this.perMode = const [],
    this.tracingDone = const [],
  });

  factory AngkaReport.fromJson(Map<String, dynamic> json) {
    final range = json['range'] as Map<String, dynamic>? ?? const {};
    return AngkaReport(
      age: _int(json['age'], 3),
      level: _int(json['level']),
      min: _int(range['min'], 1),
      max: _int(range['max'], 1),
      levelsDone: _int(json['levels_done']),
      levelsTotal: _int(json['levels_total']),
      stars: _int(json['stars']),
      starsMax: _int(json['stars_max']),
      daysPlayedWeek: _int(json['days_played_week']),
      perCount: [
        for (final r in (json['per_count'] as List? ?? const []))
          AngkaCountAccuracy(
            _int((r as Map)['count']),
            _int(r['attempts']),
            (r['first_correct_pct'] as num?)?.toInt(),
          ),
      ],
      perMode: [
        for (final r in (json['per_mode'] as List? ?? const []))
          AngkaModeAccuracy(
            (r as Map)['mode'] as String? ?? '',
            _int(r['attempts']),
            (r['pct'] as num?)?.toInt(),
            [for (final l in (r['levels'] as List? ?? const [])) _int(l)],
          ),
      ],
      tracingDone: [
        for (final d in (json['tracing_done'] as List? ?? const [])) _int(d),
      ],
    );
  }

  /// Counts answered at least twice and below 85% first time, weakest
  /// first — the ones the next questions lean on.
  List<int> get weakCounts {
    final weak =
        [
          for (final c in perCount)
            if (c.pct != null && c.attempts >= 2 && c.pct! < 85) c,
        ]..sort(
          (a, b) => a.pct! != b.pct!
              ? a.pct!.compareTo(b.pct!)
              : a.count.compareTo(b.count),
        );
    return [for (final c in weak.take(3)) c.count]..sort();
  }

  @override
  List<Object?> get props => [
    age,
    level,
    min,
    max,
    levelsDone,
    levelsTotal,
    stars,
    starsMax,
    daysPlayedWeek,
    perCount,
    perMode,
    tracingDone,
  ];
}
