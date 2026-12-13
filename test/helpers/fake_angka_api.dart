import 'package:arunika_app/core/angka/question_generator.dart';
import 'package:arunika_app/data/api/angka_api.dart';
import 'package:arunika_app/data/api/huruf_api.dart';
import 'package:dio/dio.dart';

/// In-memory `/learn/angka` backend for repository, cubit and widget tests.
/// It scores sessions with the real generator, as the server does.
class FakeAngkaApi implements AngkaApi {
  bool premium;
  final List<Map<String, dynamic>> numbers;
  final List<Map<String, dynamic>> levels;
  final Map<String, Map<String, dynamic>> progressRows = {};
  final Map<String, Map<String, dynamic>> sessions = {};
  final List<String> calls = [];

  /// When set, the next N writes (tries and completes) fail with
  /// [failStatus] (null = network error).
  int failWrites = 0;

  /// When set, the next N manifest fetches get no answer (a dropped
  /// connection).
  int failManifests = 0;
  int? failStatus;

  /// When set, the next N completes fail with a network error.
  int failCompletes = 0;

  /// The seed handed to new sessions.
  int nextSeed = 42;

  /// The age group the child starts at (their age, clamped to 3–6).
  int startAge = 3;
  Map<String, dynamic>? reportBody;

  /// The child's age in the manifest, digits with a tracing guide (stroke
  /// paths on the 300 grid) and digits traced so far.
  int? childAge = 5;
  final Map<int, List<Map<String, dynamic>>> tracing = {
    7: [
      {'order': 1, 'label': 'Garis atas', 'path': 'M60 60 L240 60'},
      {'order': 2, 'label': 'Garis miring', 'path': 'M240 60 L120 260'},
    ],
    3: [
      {'order': 1, 'label': 'Garis', 'path': 'M60 60 L240 60'},
    ],
  };
  final List<int> tracingDone = [];

  /// A two-digit number has no guide of its own: it is served as its digits,
  /// as the server does.
  bool _inParts(int v) =>
      v >= 10 && tracing.containsKey(v ~/ 10) && tracing.containsKey(v % 10);

  Map<String, dynamic>? _tebalkan(int v) {
    final strokes = _inParts(v) ? <Map<String, dynamic>>[] : tracing[v];
    if (strokes == null) return null;
    return {
      'strokes': strokes,
      if (_inParts(v))
        'parts': [
          {'digit': v ~/ 10, 'strokes': tracing[v ~/ 10]},
          {'digit': v % 10, 'strokes': tracing[v % 10]},
        ],
      'tolerance': 'loose',
      'mirror_ok': true,
      'enforce_direction': false,
      'min_age': 4,
      'feedback': {
        'title': 'Rapi sekali!',
        'wrong_direction': 'Hampir! Yuk mulai dari titik 1 di atas.',
        'body':
            'Angka {n} sudah kamu tebalkan sendiri. Besok coba angka {next}, ya.',
      },
    };
  }

  String etag = '"v1"';

  FakeAngkaApi({
    this.premium = false,
    List<Map<String, dynamic>>? numbers,
    List<Map<String, dynamic>>? levels,
  }) : numbers = numbers ?? defaultNumbers(),
       levels = levels ?? defaultLevels();

  static const names = [
    'satu',
    'dua',
    'tiga',
    'empat',
    'lima',
    'enam',
    'tujuh',
    'delapan',
    'sembilan',
    'sepuluh',
  ];

  static List<Map<String, dynamic>> defaultNumbers() => [
    for (var v = 1; v <= 10; v++)
      {'value': v, 'name': names[v - 1], 'is_free': v <= 5},
  ];

  /// Level 1 (age 3, free, number pad, 1–5 in a row so tests can tap
  /// pictures predictably), Level 2 (age 3, 1–10) and Level 3 (age 4,
  /// 11–20). The fake opens levels in order from the starting age like the
  /// server; paid levels leave a non-subscriber's chain.
  static List<Map<String, dynamic>> defaultLevels() => [
    level('l1', 'Hitung 1 sampai 5', 1, 5, layout: 'row', free: true),
    level('l2', 'Hitung 1 sampai 10', 1, 10),
    level('l3', 'Hitung 11 sampai 20', 11, 20, age: 4),
  ];

  static Map<String, dynamic> level(
    String id,
    String name,
    int min,
    int max, {
    int age = 3,
    bool free = false,
    String mode = 'pad',
    String layout = 'scatter',
    int questions = 10,
    int maxWrongTries = 2,
    Map<String, dynamic>? distractors,
  }) => {
    'id': id,
    'name': name,
    'age': age,
    'is_free': free,
    'range': {'min': min, 'max': max},
    'question_count': questions,
    'answer_mode': mode,
    'version': 1,
    'layout': layout,
    'object_ids': ['apel', 'bola'],
    'distractors':
        distractors ??
        {'enabled': false, 'min': 0, 'max': 0, 'object_ids': <String>[]},
    'review': {'count': 0, 'min': 0, 'max': 0},
    'easy_first': false,
    'weak_weighting': false,
    'max_wrong_tries': maxWrongTries,
    'stars': mode == 'pick3' ? {'three': 10, 'two': 8} : {'three': 9, 'two': 7},
    'feedback': {
      'success': 'Hebat! Benar!',
      'retry': 'Hampir benar!',
      'hint': 'Sentuh {benda} satu per satu sambil menyebut 1, 2, 3…',
    },
  };

  static Map<String, dynamic> object(String id) => {
    'id': id,
    'name': id,
    'question_text': 'Ada berapa $id?',
    'image_url': '',
    'question_audio_url': 'https://media.test/$id.mp3',
    'hidden': false,
  };

  Map<String, String> countAudio(int max) => {
    for (var v = 1; v <= max; v++) '$v': 'https://media.test/count-$v.mp3',
  };

  DioException _error(String path, int? status, [String? code]) =>
      status == null
      ? DioException.connectionError(
          requestOptions: RequestOptions(path: path),
          reason: 'offline',
        )
      : DioException(
          requestOptions: RequestOptions(path: path),
          response: Response(
            requestOptions: RequestOptions(path: path),
            statusCode: status,
            data: {
              'code':
                  code ??
                  switch (status) {
                    402 => 'PREMIUM_REQUIRED',
                    409 => 'LEVEL_LOCKED',
                    _ => 'X',
                  },
            },
          ),
          type: DioExceptionType.badResponse,
        );

  Map<String, dynamic> _level(String id) =>
      levels.firstWhere((l) => l['id'] == id);

  /// The effective starting age: [startAge] when it has levels, else the
  /// nearest older group, else the nearest younger one.
  int get _start {
    final ages = {for (final l in levels) l['age'] as int};
    if (ages.contains(startAge)) return startAge;
    for (var a = startAge + 1; a <= 6; a++) {
      if (ages.contains(a)) return a;
    }
    for (var a = startAge - 1; a >= 3; a--) {
      if (ages.contains(a)) return a;
    }
    return startAge;
  }

  int get _startIndex => levels.indexWhere((l) => l['age'] == _start);

  bool _accessible(int i) => premium || levels[i]['is_free'] == true;

  String? _prerequisite(String id) {
    final i = levels.indexWhere((l) => l['id'] == id);
    final start = _startIndex;
    if (start < 0 || i <= start) return null;
    for (var j = i - 1; j >= start; j--) {
      if (_accessible(j)) return levels[j]['id'] as String;
    }
    return null;
  }

  bool _levelLocked(String id) =>
      !_accessible(levels.indexWhere((l) => l['id'] == id));

  List<Map<String, dynamic>> _changes(int i) {
    if (i == 0) return [];
    final a = levels[i - 1], b = levels[i];
    return [
      if ((a['range'] as Map)['min'] != (b['range'] as Map)['min'] ||
          (a['range'] as Map)['max'] != (b['range'] as Map)['max'])
        {'field': 'range', 'from': a['range'], 'to': b['range']},
      if (a['layout'] != b['layout'])
        {'field': 'layout', 'from': a['layout'], 'to': b['layout']},
      if (a['answer_mode'] != b['answer_mode'])
        {
          'field': 'answer_mode',
          'from': a['answer_mode'],
          'to': b['answer_mode'],
        },
      if ((a['distractors'] as Map)['enabled'] !=
          (b['distractors'] as Map)['enabled'])
        {
          'field': 'distractors',
          'from': (a['distractors'] as Map)['enabled'],
          'to': (b['distractors'] as Map)['enabled'],
        },
    ];
  }

  bool _numberLocked(int v) =>
      !(numbers.firstWhere((n) => n['value'] == v)['is_free'] as bool) &&
      !premium;

  void _maybeFail(String path) {
    if (failWrites > 0) {
      failWrites--;
      throw _error(path, failStatus);
    }
  }

  @override
  Dio get dio => throw UnimplementedError();

  @override
  Future<ManifestResponse> fetchManifest({
    String? etag,
    String? childId,
  }) async {
    calls.add('manifest ${etag ?? '-'}');
    if (failManifests > 0) {
      failManifests--;
      throw _error('manifest', null);
    }
    // Like the server's hash of the whole body.
    final current =
        '${this.etag}-$premium-$_start-$childAge-$tracingDone-${[for (final l in levels) l['is_free']]}';
    if (etag == current) return ManifestResponse(null, current);
    return ManifestResponse({
      'premium': premium,
      'child_age': childAge,
      'tracing_done': [...tracingDone],
      'start_age': _start,
      'start_level_id': _startIndex < 0 ? null : levels[_startIndex]['id'],
      'age_groups': [
        for (final a in {for (final l in levels) l['age'] as int})
          {
            'age': a,
            'level_count': levels.where((l) => l['age'] == a).length,
            'range_max': [
              for (final l in levels)
                if (l['age'] == a) (l['range'] as Map)['max'] as int,
            ].reduce((x, y) => x > y ? x : y),
          },
      ],
      'numbers': [
        for (final n in numbers)
          {
            ...n,
            'locked': _numberLocked(n['value'] as int),
            'tracing':
                tracing.containsKey(n['value']) ||
                    _inParts(n['value'] as int)
                ? {'min_age': 4}
                : null,
          },
      ],
      'levels': [
        for (var i = 0; i < levels.length; i++)
          {
            ...levels[i],
            'number': i + 1,
            'distractors': (levels[i]['distractors'] as Map)['enabled'],
            'changes': _changes(i),
            'prerequisite_id': _prerequisite(levels[i]['id'] as String),
            'locked': _levelLocked(levels[i]['id'] as String),
          },
      ],
    }, current);
  }

  @override
  Future<Map<String, dynamic>> fetchNumber(int value) async {
    calls.add('number $value');
    if (_numberLocked(value)) throw _error('$value', 402);
    return {
      'value': value,
      'name': numbers.firstWhere((n) => n['value'] == value)['name'],
      'audio_url': 'https://media.test/n-$value.mp3',
      'object': object('apel'),
      'count_audio': countAudio(value),
      'tebalkan': _tebalkan(value),
    };
  }

  @override
  Future<List<dynamic>> completeTracing(String childId, int digit) async {
    calls.add('trace $digit');
    if (_numberLocked(digit)) throw _error('$digit', 402);
    if (!tracingDone.contains(digit)) tracingDone.add(digit);
    tracingDone.sort();
    return [...tracingDone];
  }

  @override
  Future<List<dynamic>> fetchProgress(String childId) async {
    calls.add('progress $childId');
    return [
      for (final p in progressRows.values)
        {
          ...p,
          'current_session': p['current_session_id'] == null
              ? null
              : _currentSession(p['current_session_id'] as String),
        },
    ];
  }

  Map<String, dynamic> _currentSession(String id) {
    final s = sessions[id]!;
    final qs = questionsOf(id);
    var answered = 0;
    for (final a in s['answers'] as List) {
      final tries = (a['tries'] as List).cast<int>();
      if (_finished(
        s['level_id'] as String,
        qs[(a['q'] as int) - 1].count,
        tries,
      )) {
        answered++;
      }
    }
    return {
      'id': id,
      'answers': s['answers'],
      'question_count': qs.length,
      'answered': answered,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  bool _finished(String levelId, int count, List<int> tries) {
    final max = _level(levelId)['max_wrong_tries'] as int;
    return tries.contains(count) || (max > 0 && tries.length >= max);
  }

  /// A session's questions, as the server regenerates them.
  List<AngkaQuestion> questionsOf(String sessionId) {
    final s = sessions[sessionId]!;
    final l = _level(s['level_id'] as String);
    final range = l['range'] as Map<String, dynamic>;
    final d = l['distractors'] as Map<String, dynamic>;
    final mixed = l['layout'] == 'mixed' && d['enabled'] == true;
    return AngkaGenerator.generate(
      min: range['min'] as int,
      max: range['max'] as int,
      count: l['question_count'] as int,
      objectIds: (s['object_ids'] as List).cast<String>(),
      layout: l['layout'] as String,
      seed: s['seed'] as int,
      distractorIds: mixed
          ? (d['object_ids'] as List).cast<String>()
          : const [],
      distractorMin: mixed ? d['min'] as int : 0,
      distractorMax: mixed ? d['max'] as int : 0,
    );
  }

  @override
  Future<Map<String, dynamic>> startSession(
    String childId,
    String levelId, {
    bool restart = false,
  }) async {
    calls.add('start $levelId${restart ? ' restart' : ''}');
    if (_levelLocked(levelId)) throw _error(levelId, 402);
    final l = _level(levelId);
    final pre = _prerequisite(levelId);
    if (pre != null && progressRows[pre]?['completed'] != true) {
      throw _error(levelId, 409, 'LEVEL_LOCKED');
    }
    final prog = progressRows[levelId] ??= {
      'level_id': levelId,
      'best_stars': 0,
      'completed': false,
      'current_session_id': null,
    };
    var id = prog['current_session_id'] as String?;
    if (id == null || restart) {
      id = 's${sessions.length + 1}';
      sessions[id] = {
        'session_id': id,
        'level_id': levelId,
        'level_version': 1,
        'seed': nextSeed,
        'object_ids': l['object_ids'],
        'distractor_ids': (l['distractors'] as Map)['object_ids'],
        'weak_counts': <int>[],
        'answers': <Map<String, dynamic>>[],
        'status': 'in_progress',
      };
      prog['current_session_id'] = id;
    }
    final s = sessions[id]!;
    final max = (l['range'] as Map)['max'] as int;
    return {
      ...s,
      'answers': [
        for (final a in s['answers'] as List)
          {'q': a['q'], 'tries': List<int>.from(a['tries'] as List)},
      ],
      'content': l,
      'objects': [
        for (final o in [
          ...l['object_ids'] as List,
          ...(l['distractors'] as Map)['object_ids'] as List,
        ])
          object('$o'),
      ],
      'count_audio': countAudio(max),
    };
  }

  @override
  Future<Map<String, dynamic>> recordTry(
    String childId,
    String sessionId, {
    required int q,
    required int attempt,
    required int answer,
  }) async {
    calls.add('try $sessionId q$q #$attempt=$answer');
    _maybeFail(sessionId);
    final s = sessions[sessionId]!;
    final answers = s['answers'] as List<Map<String, dynamic>>;
    var a = answers.where((a) => a['q'] == q).firstOrNull;
    if (a == null) {
      a = {'q': q, 'tries': <int>[]};
      answers.add(a);
    }
    final tries = a['tries'] as List<int>;
    if (attempt != tries.length + 1) {
      throw _error(sessionId, 422, 'INVALID_TRY');
    }
    tries.add(answer);
    return {'q': q, 'try': attempt, 'correct': false, 'finished': false};
  }

  @override
  Future<Map<String, dynamic>> complete(
    String childId,
    String sessionId,
  ) async {
    calls.add('complete $sessionId');
    _maybeFail(sessionId);
    if (failCompletes > 0) {
      failCompletes--;
      throw _error(sessionId, null);
    }
    final s = sessions[sessionId]!;
    final qs = questionsOf(sessionId);
    final answers = s['answers'] as List<Map<String, dynamic>>;
    var finished = 0, first = 0;
    for (final a in answers) {
      final tries = a['tries'] as List<int>;
      final count = qs[(a['q'] as int) - 1].count;
      if (_finished(s['level_id'] as String, count, tries)) finished++;
      if (tries.isNotEmpty && tries.first == count) first++;
    }
    if (finished < qs.length) {
      throw _error(sessionId, 422, 'SESSION_INCOMPLETE');
    }
    final st = _level(s['level_id'] as String)['stars'] as Map;
    final stars = first >= (st['three'] as int)
        ? 3
        : first >= (st['two'] as int)
        ? 2
        : 1;
    final prog = progressRows[s['level_id']]!;
    final wasDone = prog['completed'] == true;
    final best = (prog['best_stars'] as int) > stars
        ? prog['best_stars'] as int
        : stars;
    prog
      ..['best_stars'] = best
      ..['completed'] = true
      ..['current_session_id'] = null;
    s['status'] = 'completed';
    final i = levels.indexWhere((l) => l['id'] == s['level_id']);
    final unlocked = [
      if (!wasDone)
        for (var j = i + 1; j < levels.length; j++)
          if (_accessible(j) &&
              _prerequisite(levels[j]['id'] as String) == s['level_id'])
            levels[j],
    ];
    final newGroup = unlocked.any((l) => l['age'] != levels[i]['age']);
    return {
      'stars': stars,
      'first_correct': first,
      'best_stars': best,
      'unlocked_level_ids': [for (final l in unlocked) l['id']],
      'age_group_completed': newGroup ? levels[i]['age'] : null,
    };
  }

  @override
  Future<Map<String, dynamic>> fetchReport(String childId) async {
    calls.add('report');
    return reportBody ??
        {
          'age': _start,
          'level': 1,
          'range': {'min': 1, 'max': 3},
          'levels_done': 0,
          'levels_total': 2,
          'stars': 0,
          'stars_max': 6,
          'days_played_week': 0,
          'per_count': [
            for (var c = 1; c <= 3; c++)
              {'count': c, 'attempts': 0, 'first_correct_pct': null},
          ],
          'per_mode': <Map<String, dynamic>>[],
          'tracing_done': [...tracingDone],
        };
  }
}
