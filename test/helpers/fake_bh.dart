import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/features/berburu_huruf/data/bh_api.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_storage.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

const bola = BhWord(
  id: 1,
  letter: 'B',
  word: 'bola',
  syllables: ['bo', 'la'],
  english: 'ball',
  modelLabels: ['ball'],
);
const buku = BhWord(
  id: 2,
  letter: 'B',
  word: 'buku',
  syllables: ['bu', 'ku'],
  modelLabels: ['book'],
);
const gelas = BhWord(
  id: 3,
  letter: 'G',
  word: 'gelas',
  syllables: ['ge', 'las'],
  modelLabels: ['cup'],
);
const pisau = BhWord(
  id: 4,
  letter: 'P',
  word: 'pisau',
  modelLabels: ['knife'],
  unsafe: true,
);

const fakePack = BhPack(version: 1, words: [bola, buku, gelas, pisau]);

Map<String, dynamic> wordJson(BhWord w) => {
  'id': w.id,
  'letter': w.letter,
  'word': w.word,
  'syllables': w.syllables,
  'model_labels': w.modelLabels,
  'unsafe': w.unsafe,
};

/// In-memory `/bh` backend. [offline] drops every call without an answer.
class FakeBhApi implements BhApi {
  bool offline = false;
  int? failStatus;
  Map<String, dynamic>? failBody;
  Map<String, dynamic> serverAnswer = {'word_id': null, 'confidence': 0};
  Map<String, dynamic> quotaBody = {
    'premium': false,
    'remaining': 1,
    'offline_token': 'tok',
    'offline_token_day': '2026-12-04',
  };
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];
  final List<dynamic> kamusRows = [];

  void _call(String name, [Map<String, dynamic>? body]) {
    final options = RequestOptions(path: name);
    if (offline) throw DioException(requestOptions: options);
    if (failStatus != null) {
      throw DioException(
        requestOptions: options,
        response: Response(
          requestOptions: options,
          statusCode: failStatus,
          data: failBody,
        ),
      );
    }
    calls.add(name);
    if (body != null) bodies.add(body);
  }

  @override
  Dio get dio => throw UnimplementedError();

  @override
  Future<BhPackResponse> fetchPack({String? etag}) async {
    _call('pack');
    if (etag == '"v1"') return BhPackResponse(null, etag);
    return BhPackResponse({
      'version': 1,
      'device_threshold': 0.8,
      'words': [for (final w in fakePack.words) wordJson(w)],
    }, '"v1"');
  }

  @override
  Future<Map<String, dynamic>> quota(String childId) async {
    _call('quota');
    return quotaBody;
  }

  @override
  Future<Map<String, dynamic>> startHunt(
    String childId,
    Map<String, dynamic> body,
  ) async {
    _call('hunt', body);
    return {
      'id': body['id'] ?? 'hunt-1',
      'letter': body['letter'],
      'level': body['level'],
    };
  }

  @override
  Future<Map<String, dynamic>> serverCheck(
    String childId,
    String huntId,
    Uint8List jpeg,
    List<int> candidates,
  ) async {
    _call('server');
    return serverAnswer;
  }

  @override
  Future<void> recordCheck(String childId, Map<String, dynamic> body) async =>
      _call('check', body);

  @override
  Future<void> report(String childId, String checkId, int? actual) async =>
      _call('report');

  @override
  Future<List<dynamic>> kamus(String childId) async {
    _call('kamus');
    return kamusRows;
  }

  @override
  Future<void> syncKamus(
    String childId,
    List<Map<String, dynamic>> entries,
  ) async => _call('syncKamus', entries.first);

  @override
  Future<void> authorizeExport(String childId) async => _call('export');

  Map<String, dynamic> reportBody = {
    'from': '2026-11-30',
    'to': '2026-12-06',
    'full': false,
    'found': 3,
    'letters_known': 2,
    'built': 1,
  };

  @override
  Future<Map<String, dynamic>> parentReport(String childId) async {
    _call('parentReport');
    return reportBody;
  }
}

class FakeRecognizer implements BhRecognizer {
  List<BhLabel> labels;
  Uint8List? upload = Uint8List.fromList([1]);

  FakeRecognizer([this.labels = const []]);

  @override
  Future<List<BhLabel>> label(String path) async => labels;

  @override
  Future<Uint8List?> prepareUpload(String path) async => upload;
}

class FakeBhAudio implements HurufAudio {
  final List<String> played = [];

  @override
  Future<bool> play(String url) async {
    played.add(url);
    return true;
  }

  @override
  void dispose() {}
}

/// Storage in memory: real file I/O doesn't complete inside widget tests.
class MemoryBhStorage implements BhStorage {
  final Map<String, Object> files = {};

  @override
  Future<Object?> readJson(String name) async => files[name];

  @override
  Future<void> writeJson(String name, Object value) async =>
      files[name] = value;

  @override
  Future<String> savePhoto(String childId, int wordId, String source) async =>
      source;

  @override
  Future<void> deletePhotos(String childId) async {}

  @override
  Future<void> deleteAll() async => files.clear();
}

BhStorage tempBhStorage() {
  final dir = Directory.systemTemp.createTempSync('bh');
  return BhStorage(() async => dir);
}

BhSession fakeSession({
  FakeBhApi? api,
  FakeRecognizer? recognizer,
  BhQuota quota = const BhQuota(),
  List<String>? paywalls,
}) => BhSession(
  repository: BhRepository(api ?? FakeBhApi(), MemoryBhStorage()),
  recognizer: recognizer ?? FakeRecognizer(),
  audio: FakeBhAudio(),
  viewfinder: (onPhoto) => Center(
    child: TextButton(
      onPressed: () => onPhoto('/nowhere.jpg'),
      child: const Text('shoot'),
    ),
  ),
  openPaywall: (_) async => paywalls?.add('paywall'),
  childId: 'c1',
  childName: 'Dina',
  pack: fakePack,
  quota: quota,
);
