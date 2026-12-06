import 'package:arunika_app/data/api/nature_api.dart';
import 'package:dio/dio.dart';

/// In-memory `/children/:id/nature` backend for repository, cubit and widget
/// tests. It records what was called, so a test can check what did *not*
/// happen — a refused photo must never reach `createUpload`.
class FakeNatureApi implements NatureApi {
  final List<String> calls = [];
  final List<Map<String, dynamic>> identifyBodies = [];
  final List<Map<String, dynamic>> saveBodies = [];
  final List<String> refusals = [];
  List<int>? uploadedBytes;

  Map<String, dynamic> config;
  Map<String, dynamic> answer;
  Map<String, dynamic> journal;
  Map<String, dynamic> saveResult;

  /// When set, the next call of that name throws this error.
  final Map<String, DioException> failures = {};

  /// A presigned URL to hand back from createUpload; empty means the bytes go
  /// through the backend instead.
  String uploadUrl = '';

  FakeNatureApi({
    Map<String, dynamic>? config,
    Map<String, dynamic>? answer,
    Map<String, dynamic>? journal,
    Map<String, dynamic>? saveResult,
  }) : config = config ?? defaultConfig(),
       answer = answer ?? defaultAnswer(),
       journal = journal ?? defaultJournal(),
       saveResult = saveResult ?? defaultSaveResult();

  static Map<String, dynamic> defaultConfig({
    bool enabled = true,
    bool purchased = true,
    bool consentAccepted = true,
    int remaining = 5,
  }) => {
    'enabled': enabled,
    'purchased': purchased,
    'consent_accepted': consentAccepted,
    'terms_version': '2026-12-01',
    'remaining_today': remaining,
    'daily_limit': 30,
    'level_thresholds': [1, 10, 20],
    'device': {
      'face_area_min': 0.04,
      'blur_variance_min': 100,
      'brightness_min': 40,
      'label_confidence': 0.5,
    },
  };

  static Map<String, dynamic> defaultAnswer({
    String level = 'ok',
    String name = 'Bunga Mawar',
    String? speciesId = 'sp-1',
    List<Map<String, dynamic>> options = const [],
    bool plantNetCredit = false,
  }) => {
    'identification_id': 'ident-1',
    'remaining_today': 4,
    'answer': {
      'band': options.isEmpty ? 'high' : 'medium',
      'content_source': 'curated',
      'group': 'flower',
      'species_id': speciesId,
      'name': name,
      'name_audio_url': 'https://cdn.test/name.mp3',
      'facts': [
        {'text': 'Kelopaknya lima', 'audio_url': 'https://cdn.test/f1.mp3'},
        {'text': 'Lebah suka bunganya', 'audio_url': ''},
      ],
      'talk_prompt': 'Coba hitung kelopaknya',
      'safety': {
        'level': level,
        'message': level == 'ok' ? 'Boleh dilihat' : 'Jangan dipegang ya',
        'audio_url': 'https://cdn.test/safety.mp3',
        'first_aid': level == 'ok' ? '' : 'Kalau tersentuh, cuci tangan.',
      },
      'options': options,
      'plantnet_credit': plantNetCredit,
    },
  };

  static Map<String, dynamic> defaultJournal() => {
    'entries': [
      {
        'id': 'e1',
        'species_id': 'sp-1',
        'name': 'Bunga Mawar',
        'group': 'flower',
        'safety_level': 'ok',
        'times_found': 2,
        'has_card': true,
        'first_found_at': '2026-11-30T03:00:00Z',
        'last_found_at': '2026-12-01T03:00:00Z',
      },
    ],
    'level': 2,
    'species_count': 4,
    'next_level_at': 10,
    'badges': [
      {'id': 'b1', 'code': 'pengamat', 'title': 'Pengamat'},
    ],
    'missions': [
      {
        'mission_id': 'm1',
        'code': 'tiga_bunga',
        'title': 'Temukan 3 bunga',
        'progress': 3,
        'count': 3,
        'completed': true,
        'claimed': false,
      },
    ],
  };

  static Map<String, dynamic> defaultSaveResult() => {
    'entry': {
      'id': 'e1',
      'species_id': 'sp-1',
      'name': 'Bunga Mawar',
      'group': 'flower',
      'safety_level': 'ok',
      'first_found_at': '2026-12-01T03:00:00Z',
      'last_found_at': '2026-12-01T03:00:00Z',
    },
    'level_up': null,
    'new_badges': [],
    'mission_updates': [],
    'card_match': null,
  };

  void _maybeFail(String name) {
    final failure = failures.remove(name);
    if (failure != null) throw failure;
  }

  static DioException networkError() => DioException(
    requestOptions: RequestOptions(path: '/'),
    type: DioExceptionType.connectionError,
  );

  static DioException coded(int status, String code) => DioException(
    requestOptions: RequestOptions(path: '/'),
    response: Response(
      requestOptions: RequestOptions(path: '/'),
      statusCode: status,
      data: {'code': code},
    ),
  );

  @override
  Dio get dio => Dio();

  @override
  Future<String> Function() get deviceId =>
      () async => 'device-test';

  @override
  Future<Map<String, dynamic>> fetchConfig(String childId) async {
    calls.add('config');
    _maybeFail('config');
    return config;
  }

  @override
  Future<String> acceptTerms(String childId, String termsVersion) async {
    calls.add('consent:$termsVersion');
    _maybeFail('consent');
    config = {...config, 'consent_accepted': true};
    return termsVersion;
  }

  @override
  Future<void> reportRefusedCapture(String childId, String reason) async {
    calls.add('refused:$reason');
    refusals.add(reason);
    _maybeFail('refused');
  }

  @override
  Future<Map<String, dynamic>> createUpload(String childId) async {
    calls.add('upload');
    _maybeFail('upload');
    return {
      'photo_key': 'nature/tmp/$childId/photo.jpg',
      'upload_url': uploadUrl,
    };
  }

  @override
  Future<void> putToPresignedUrl(
    String uploadUrl,
    List<int> bytes, {
    String contentType = 'image/jpeg',
  }) async {
    calls.add('put');
    uploadedBytes = bytes;
  }

  @override
  Future<void> uploadData(
    String childId,
    String photoKey,
    List<int> bytes,
  ) async {
    calls.add('upload-data');
    uploadedBytes = bytes;
  }

  @override
  Future<Map<String, dynamic>> identify(
    String childId, {
    required String photoKey,
    String groupHint = '',
    List<String> hintLabels = const [],
  }) async {
    calls.add('identify');
    identifyBodies.add({
      'photo_key': photoKey,
      'group_hint': groupHint,
      'hint_labels': hintLabels,
    });
    _maybeFail('identify');
    return answer;
  }

  @override
  Future<Map<String, dynamic>> pick(
    String childId,
    String identificationId,
    String? speciesId,
  ) async {
    calls.add('pick:$speciesId');
    _maybeFail('pick');
    return answer;
  }

  @override
  Future<void> markWrong(String childId, String identificationId) async {
    calls.add('wrong');
    _maybeFail('wrong');
  }

  @override
  Future<Map<String, dynamic>> saveToJournal(
    String childId, {
    required String clientId,
    required String identificationId,
    required String speciesId,
    String placeLabel = '',
  }) async {
    calls.add('save');
    saveBodies.add({
      'client_id': clientId,
      'identification_id': identificationId,
      'species_id': speciesId,
      'place_label': placeLabel,
    });
    _maybeFail('save');
    return saveResult;
  }

  @override
  Future<Map<String, dynamic>> fetchJournal(String childId) async {
    calls.add('journal');
    _maybeFail('journal');
    return journal;
  }

  @override
  Future<Map<String, dynamic>> claimMission(
    String childId,
    String missionId,
  ) async {
    calls.add('claim:$missionId');
    _maybeFail('claim');
    return {
      'mission_id': missionId,
      'code': 'tiga_bunga',
      'title': 'Temukan 3 bunga',
      'progress': 3,
      'count': 3,
      'completed': true,
      'claimed': true,
    };
  }
}
