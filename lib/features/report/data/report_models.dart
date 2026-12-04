/// Laporan Orang Tua payloads. Premium keys are absent for a free account
/// and parse to null.
library;

enum ReportState { strong, nearly, practice }

ReportState reportState(Object? v) => switch (v) {
  'strong' => ReportState.strong,
  'nearly' => ReportState.nearly,
  _ => ReportState.practice,
};

int _int(Object? v, [int or = 0]) => (v as num?)?.toInt() ?? or;
Map<String, dynamic> _map(Object? v) =>
    v is Map<String, dynamic> ? v : const {};
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) => [
  for (final e in (v as List? ?? const [])) f(e as Map<String, dynamic>),
];

class DeviceMinutes {
  final String id;
  final String kind;
  final int minutes;

  const DeviceMinutes(this.id, this.kind, this.minutes);
}

class WeeklyNumbers {
  final int minutes;
  final int? minutesPrev;
  final String? minutesSince;
  final int activeDays;
  final int found;
  final List<DeviceMinutes> devices;
  final String? favourite;
  final bool hasActivity;

  const WeeklyNumbers({
    this.minutes = 0,
    this.minutesPrev,
    this.minutesSince,
    this.activeDays = 0,
    this.found = 0,
    this.devices = const [],
    this.favourite,
    this.hasActivity = false,
  });

  factory WeeklyNumbers.fromJson(Map<String, dynamic> j) => WeeklyNumbers(
    minutes: _int(j['minutes']),
    minutesPrev: (j['minutes_prev'] as num?)?.toInt(),
    minutesSince: j['minutes_since'] as String?,
    activeDays: _int(j['active_days']),
    found: _int(j['found']),
    devices: _list(
      j['devices'],
      (d) => DeviceMinutes('${d['id']}', '${d['kind']}', _int(d['minutes'])),
    ),
    favourite: j['favourite'] as String?,
    hasActivity: j['has_activity'] as bool? ?? false,
  );
}

class FeatureCard {
  final String feature;
  final bool playedThisWeek;
  final int strongLetters;
  final int totalLetters;
  final int min;
  final int max;
  final int levelsDone;
  final int levelsTotal;
  final String? tip;
  final bool tipLocked;

  const FeatureCard({
    required this.feature,
    this.playedThisWeek = true,
    this.strongLetters = 0,
    this.totalLetters = 26,
    this.min = 1,
    this.max = 5,
    this.levelsDone = 0,
    this.levelsTotal = 0,
    this.tip,
    this.tipLocked = false,
  });

  factory FeatureCard.fromJson(Map<String, dynamic> j) => FeatureCard(
    feature: '${j['feature']}',
    playedThisWeek: j['played_this_week'] as bool? ?? false,
    strongLetters: _int(j['strong_letters']),
    totalLetters: _int(j['total_letters'], 26),
    min: _int(_map(j['range'])['min'], 1),
    max: _int(_map(j['range'])['max'], 1),
    levelsDone: _int(j['levels_done']),
    levelsTotal: _int(j['levels_total']),
    tip: j['tip'] as String?,
    tipLocked: j['tip_locked'] as bool? ?? false,
  );
}

class LearningReport {
  final String childId;
  final String childName;
  final String week;
  final DateTime from;
  final DateTime to;
  final bool isCurrent;
  final String? prevWeek;
  final String? nextWeek;
  final DateTime generatedAt;
  final bool premium;
  final WeeklyNumbers weekly;
  final List<FeatureCard> features;

  /// The payload as received, which is what gets cached.
  final Map<String, dynamic> json;

  const LearningReport({
    required this.childId,
    required this.childName,
    required this.week,
    required this.from,
    required this.to,
    required this.isCurrent,
    this.prevWeek,
    this.nextWeek,
    required this.generatedAt,
    required this.premium,
    required this.weekly,
    required this.features,
    required this.json,
  });

  factory LearningReport.fromJson(Map<String, dynamic> j) => LearningReport(
    childId: '${_map(j['child'])['id']}',
    childName: '${_map(j['child'])['name']}',
    week: '${j['week']}',
    from: DateTime.parse('${j['from']}'),
    to: DateTime.parse('${j['to']}'),
    isCurrent: j['is_current'] as bool? ?? false,
    prevWeek: j['prev_week'] as String?,
    nextWeek: j['next_week'] as String?,
    generatedAt: DateTime.parse('${j['generated_at']}'),
    premium: j['premium'] as bool? ?? false,
    weekly: WeeklyNumbers.fromJson(_map(j['weekly'])),
    features: _list(j['features'], FeatureCard.fromJson),
    json: j,
  );

  bool get isEmpty => features.isEmpty && !weekly.hasActivity;
}

class LetterMastery {
  final String letter;
  final ReportState state;
  final int found;
  final int built;
  final int attempts;
  final List<String> words;
  final Map<String, int> confusions;

  const LetterMastery({
    required this.letter,
    this.state = ReportState.practice,
    this.found = 0,
    this.built = 0,
    this.attempts = 0,
    this.words = const [],
    this.confusions = const {},
  });

  factory LetterMastery.fromJson(Map<String, dynamic> j) => LetterMastery(
    letter: '${j['letter']}',
    state: reportState(j['state']),
    found: _int(j['found']),
    built: _int(j['built']),
    attempts: _int(j['attempts']),
    words: [for (final w in (j['words'] as List? ?? const [])) '$w'],
    confusions: {
      for (final e in _map(j['confusions']).entries) e.key: _int(e.value),
    },
  );
}

class ReportGoal {
  final String key;
  final String status;
  final int progress;
  final int? level;

  const ReportGoal(this.key, this.status, [this.progress = 0, this.level]);
}

class HurufReport {
  final DateTime from;
  final DateTime to;
  final bool premium;
  final int found;
  final int lettersRecognised;
  final int built;
  final List<LetterMastery>? mastery;
  final List<ReportGoal>? goals;
  final String? tip;

  const HurufReport({
    required this.from,
    required this.to,
    required this.premium,
    this.found = 0,
    this.lettersRecognised = 0,
    this.built = 0,
    this.mastery,
    this.goals,
    this.tip,
  });

  factory HurufReport.fromJson(Map<String, dynamic> j) {
    final totals = _map(j['totals']);
    return HurufReport(
      from: DateTime.parse('${j['from']}'),
      to: DateTime.parse('${j['to']}'),
      premium: j['premium'] as bool? ?? false,
      found: _int(totals['found']),
      lettersRecognised: _int(totals['letters_recognised']),
      built: _int(totals['built']),
      mastery: j['mastery'] == null
          ? null
          : _list(j['mastery'], LetterMastery.fromJson),
      goals: j['goals'] == null
          ? null
          : _list(
              j['goals'],
              (g) => ReportGoal(
                '${g['key']}',
                '${g['status']}',
                _int(g['progress']),
                (g['level'] as num?)?.toInt(),
              ),
            ),
      tip: j['tip'] as String?,
    );
  }
}

class ReportCount {
  final int count;
  final int? pct;
  final ReportState? state;

  const ReportCount(this.count, this.pct, this.state);
}

class ReportMethod {
  final String mode;
  final int? pct;
  final List<int> levels;

  const ReportMethod(this.mode, this.pct, this.levels);
}

class AngkaWeekReport {
  final bool isCurrentWeek;
  final int age;
  final int level;
  final int min;
  final int max;
  final int levelsDone;
  final int levelsTotal;
  final int stars;
  final int starsMax;
  final int daysPlayedWeek;
  final List<ReportCount>? perCount;
  final List<int> weakCounts;
  final List<ReportMethod> perMethod;
  final List<int> digitsDone;
  final String? tip;

  const AngkaWeekReport({
    this.isCurrentWeek = true,
    required this.age,
    required this.level,
    required this.min,
    required this.max,
    this.levelsDone = 0,
    this.levelsTotal = 0,
    this.stars = 0,
    this.starsMax = 0,
    this.daysPlayedWeek = 0,
    this.perCount,
    this.weakCounts = const [],
    this.perMethod = const [],
    this.digitsDone = const [],
    this.tip,
  });

  factory AngkaWeekReport.fromJson(
    Map<String, dynamic> j, {
    bool isCurrentWeek = true,
  }) {
    final h = _map(j['header']);
    final range = _map(h['range']);
    return AngkaWeekReport(
      isCurrentWeek: isCurrentWeek,
      age: _int(h['age'], 3),
      level: _int(h['level']),
      min: _int(range['min'], 1),
      max: _int(range['max'], 1),
      levelsDone: _int(h['levels_done']),
      levelsTotal: _int(h['levels_total']),
      stars: _int(h['stars']),
      starsMax: _int(h['stars_max']),
      daysPlayedWeek: _int(h['days_played_week']),
      perCount: j['per_count'] == null
          ? null
          : _list(
              j['per_count'],
              (c) => ReportCount(
                _int(c['count']),
                (c['first_correct_pct'] as num?)?.toInt(),
                c['state'] == null ? null : reportState(c['state']),
              ),
            ),
      weakCounts: [for (final c in (j['weak_counts'] as List? ?? [])) _int(c)],
      perMethod: _list(
        j['per_method'],
        (m) => ReportMethod('${m['mode']}', (m['pct'] as num?)?.toInt(), [
          for (final l in (m['levels'] as List? ?? const [])) _int(l),
        ]),
      ),
      digitsDone: [
        for (final d in (j['digits'] as List? ?? const []))
          if ((d as Map)['done'] == true) _int(d['digit']),
      ],
      tip: j['tip'] as String?,
    );
  }
}
