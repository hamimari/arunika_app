import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:arunika_app/core/parent_gate/parent_gate_api.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_api.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_db.dart';
import 'package:arunika_app/features/peta_petualangan/data/pp_pack.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:arunika_app/features/peta_petualangan/domain/map_doc.dart';
import 'package:dio/dio.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const mapId = '11111111-1111-4111-8111-111111111111';
const huntId = '22222222-2222-4222-8222-222222222222';
const shareId = '33333333-3333-4333-8333-333333333333';
const apiBase = 'https://api.test';

String uuid(int n) =>
    '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

PpDb memoryDb() {
  sqfliteFfiInit();
  return PpDb.memory(databaseFactoryFfiNoIsolate);
}

/// One recorded request.
class Call {
  final String method;
  final String path;
  final Object? body;
  final Map<String, dynamic> headers;

  Call(this.method, this.path, this.body, this.headers);

  String get line => '$method $path';

  Map<String, dynamic> get json => (body as Map).cast<String, dynamic>();
}

class Reply {
  final int status;
  final Object? body;

  const Reply(this.status, [this.body]);

  /// `{"data": …}`.
  factory Reply.data(Object? data, [int status = 200]) =>
      Reply(status, {'data': data});

  factory Reply.error(
    int status,
    String code, [
    Map<String, dynamic> extra = const {},
  ]) => Reply(status, {'error': code, 'code': code, ...extra});
}

/// An HTTP server in memory. [handle] answers each call; returning a [Reply]
/// of status 0 behaves as no network.
class FakeServer implements HttpClientAdapter {
  Reply Function(Call call) handle;
  final calls = <Call>[];
  bool offline = false;

  FakeServer([Reply Function(Call)? handle])
    : handle = handle ?? ((_) => const Reply(404, {'code': 'NOT_FOUND'}));

  List<String> get lines => [for (final c in calls) c.line];

  Dio dio() =>
      Dio(BaseOptions(baseUrl: apiBase))..httpClientAdapter = this;

  PpApi api() => PpApi(dio: dio(), plain: dio(), baseUrl: apiBase);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final call = Call(
      options.method,
      options.uri.path,
      options.data,
      options.headers,
    );
    calls.add(call);
    final reply = offline ? const Reply(0) : handle(call);
    if (reply.status == 0) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    final body = reply.body;
    if (body is List<int>) {
      return ResponseBody.fromBytes(body, reply.status);
    }
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      reply.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeGateApi extends ParentGateApi {
  int challenges = 0;

  @override
  Future<GateChallenge> challenge() async {
    challenges++;
    return const GateChallenge('c1', '14 × 6');
  }

  @override
  Future<GateToken> verify(String challengeId, int answer) async =>
      GateToken('gate', DateTime.now().add(const Duration(minutes: 10)));
}

/// A gate whose token is already there.
ServerParentGate openGate() =>
    ServerParentGate(FakeGateApi())
      ..remember(
        GateToken('gate', DateTime.now().add(const Duration(minutes: 10))),
      );

class MemorySecrets implements SecretStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

Directory tempDir() {
  final dir = Directory.systemTemp.createTempSync('pp_test_');
  return dir;
}

Uint8List bundledPackBytes() =>
    File('assets/pp/pack_bundled.zip').readAsBytesSync();

/// The bundled pack, read from the asset the app ships.
PpPack bundledPack() {
  final checked = checkPack(bundledPackBytes());
  return PpPack.fromManifest(checked.manifest, (id) => checked.svg[id]);
}

/// A new map from a bundled template.
MapDoc templateDoc(String template, {String id = mapId, String? name}) {
  final doc = Map<String, dynamic>.of(bundledPack().template(template)!.doc!);
  doc['map_id'] = id;
  if (name != null) doc['name'] = name;
  return MapDoc.fromJson(doc);
}

/// Deterministic ids for tests.
String Function() counter([String prefix = 'n']) {
  var n = 0;
  return () => '$prefix${n++}';
}

final testRandom = Random(1);
