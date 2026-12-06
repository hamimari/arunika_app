import 'dart:convert';
import 'dart:typed_data';

import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

/// A record as the server holds it.
class RemoteRecord {
  final String id;
  final String childId;
  final String kind;
  final MomentTag? tag;
  final String? source;
  final DateTime momentDate;
  final Uint8List ciphertext;
  final Uint8List nonce;
  final int keyVersion;
  final int version;
  final int changeSeq;
  final bool deleted;
  final DateTime? openOn;
  final AuthorLabel? writerLabel;
  final String? updatedByDevice;

  const RemoteRecord({
    required this.id,
    required this.childId,
    required this.kind,
    this.tag,
    this.source,
    required this.momentDate,
    required this.ciphertext,
    required this.nonce,
    required this.keyVersion,
    required this.version,
    this.changeSeq = 0,
    this.deleted = false,
    this.openOn,
    this.writerLabel,
    this.updatedByDevice,
  });

  static Uint8List _b64(Object? v) =>
      v == null ? Uint8List(0) : Uint8List.fromList(base64.decode(v as String));

  factory RemoteRecord.fromJson(Map<String, dynamic> j) => RemoteRecord(
    id: j['id'] as String,
    childId: j['child_id'] as String,
    kind: j['kind'] as String? ?? 'moment',
    tag: MomentTag.values.where((t) => t.name == j['tag']).firstOrNull,
    source: j['source'] as String?,
    momentDate: parseDateOnly(j['moment_date'] as String),
    ciphertext: _b64(j['ciphertext']),
    nonce: _b64(j['nonce']),
    keyVersion: j['key_version'] as int? ?? 1,
    version: j['version'] as int? ?? 0,
    changeSeq: j['change_seq'] as int? ?? 0,
    deleted: j['deleted'] as bool? ?? false,
    openOn: j['open_on'] == null ? null : parseDateOnly(j['open_on'] as String),
    writerLabel: authorFrom(j['writer_label']),
    updatedByDevice: j['updated_by_device'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'child_id': childId,
    'kind': kind,
    'tag': tag?.name,
    'source': source,
    'moment_date': dateOnly(momentDate),
    'ciphertext': base64.encode(ciphertext),
    'nonce': base64.encode(nonce),
    'key_version': keyVersion,
    'version': version,
    'change_seq': changeSeq,
    'deleted': deleted,
  };
}

class PullPage {
  final List<RemoteRecord> records;
  final int nextCursor;
  final bool hasMore;
  final bool fullResync;
  const PullPage(this.records, this.nextCursor, this.hasMore, this.fullResync);
}

class MomenDeviceInfo {
  final String id;
  final AuthorLabel authorLabel;
  final String deviceKind;
  final String status; // pending | trusted | revoked
  final DateTime? lastSyncAt;
  final String? driveState;
  final int pendingUploads;
  final String? lastError;
  final Uint8List? driveAccountCt;
  final Uint8List? publicKey;

  const MomenDeviceInfo({
    required this.id,
    required this.authorLabel,
    this.deviceKind = 'phone',
    required this.status,
    this.lastSyncAt,
    this.driveState,
    this.pendingUploads = 0,
    this.lastError,
    this.driveAccountCt,
    this.publicKey,
  });

  bool get pending => status == 'pending';
  bool get trusted => status == 'trusted';

  factory MomenDeviceInfo.fromJson(Map<String, dynamic> j) => MomenDeviceInfo(
    id: j['id'] as String,
    authorLabel: authorFrom(j['author_label']) ?? AuthorLabel.bunda,
    deviceKind: j['device_kind'] as String? ?? 'phone',
    status: j['status'] as String? ?? 'pending',
    lastSyncAt: DateTime.tryParse(j['last_sync_at'] as String? ?? ''),
    driveState: j['drive_state'] as String?,
    pendingUploads: j['pending_uploads'] as int? ?? 0,
    lastError: j['last_error'] as String?,
    driveAccountCt: j['drive_account_ct'] == null
        ? null
        : Uint8List.fromList(base64.decode(j['drive_account_ct'] as String)),
    publicKey: j['public_key'] == null
        ? null
        : Uint8List.fromList(base64.decode(j['public_key'] as String)),
  );
}

class WrappedKey {
  final int keyVersion;
  final Uint8List wrapped;
  const WrappedKey(this.keyVersion, this.wrapped);
}

class DriveLink {
  final String folderId;
  final String status;
  final DateTime? lastBackupAt;
  final String? ownerDeviceId;
  final List<String> sharedWith;
  const DriveLink({
    required this.folderId,
    this.status = 'connected',
    this.lastBackupAt,
    this.ownerDeviceId,
    this.sharedWith = const [],
  });

  factory DriveLink.fromJson(Map<String, dynamic> j) => DriveLink(
    folderId: j['folder_id'] as String,
    status: j['status'] as String? ?? 'connected',
    lastBackupAt: DateTime.tryParse(j['last_backup_at'] as String? ?? ''),
    ownerDeviceId: j['owner_device_id'] as String?,
    sharedWith: [
      for (final s in (j['shared_with'] as List? ?? const []))
        s is Map ? '${s['device_id']}' : '$s',
    ],
  );
}

class ChildSettings {
  final bool remindersOn;
  final bool publicCheckOn;
  final List<String> hiddenEvents;
  const ChildSettings({
    this.remindersOn = true,
    this.publicCheckOn = true,
    this.hiddenEvents = const [],
  });

  factory ChildSettings.fromJson(Map<String, dynamic> j) => ChildSettings(
    remindersOn: j['reminders_on'] as bool? ?? true,
    publicCheckOn: j['public_check_on'] as bool? ?? true,
    hiddenEvents: [for (final e in (j['hidden_events'] as List? ?? const [])) '$e'],
  );
}

class HeartbeatResult {
  final bool resyncRequested;
  const HeartbeatResult(this.resyncRequested);
}

// Errors the sync and setup code reacts to.
class MomenConflict implements Exception {
  final RemoteRecord server;
  const MomenConflict(this.server);
}

class MomenRecordGone implements Exception {
  const MomenRecordGone();
}

class LetterSealed implements Exception {
  final DateTime? openOn;
  const LetterSealed(this.openOn);
}

class MomenDeviceBlocked implements Exception {
  final String code; // DEVICE_NOT_REGISTERED | DEVICE_REVOKED | DEVICE_PENDING
  const MomenDeviceBlocked(this.code);
}

class MomenApiException implements Exception {
  final int? status;
  final String? code;
  const MomenApiException(this.status, this.code);

  @override
  String toString() => 'MomenApiException($status, $code)';
}

/// `/momen/*` and `/children/:id/momen/settings` (backend task 1.10).
class MomenApi {
  final Dio? _dio;
  final Future<String> Function() _deviceId;

  MomenApi({Dio? dio, required Future<String> Function() deviceId})
    : _dio = dio,
      _deviceId = deviceId;

  Dio get dio => _dio ?? DioClient.dio;

  Future<Options> _opts({bool device = true, Map<String, dynamic>? extra}) async =>
      Options(headers: {if (device) 'X-Momen-Device': await _deviceId(), ...?extra});

  Object? _data(Response<dynamic> r) {
    final body = r.data;
    return body is Map<String, dynamic> ? body['data'] : null;
  }

  Map<String, dynamic> _map(Response<dynamic> r) =>
      (_data(r) as Map?)?.cast<String, dynamic>() ?? const {};

  List<Map<String, dynamic>> _list(Response<dynamic> r, String key) {
    final d = _data(r);
    final list = d is List ? d : (d is Map ? d[key] as List? : null);
    return [for (final e in list ?? const []) (e as Map).cast<String, dynamic>()];
  }

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on DioException catch (e) {
      final res = e.response;
      final body = res?.data is Map ? (res!.data as Map).cast<String, dynamic>() : const <String, dynamic>{};
      final code = body['code'] as String?;
      switch (res?.statusCode) {
        case 409 when code == 'VERSION_CONFLICT' && body['server'] is Map:
          throw MomenConflict(
            RemoteRecord.fromJson((body['server'] as Map).cast<String, dynamic>()),
          );
        case 410:
          throw const MomenRecordGone();
        case 423:
          throw LetterSealed(
            body['open_on'] is String ? parseDateOnly(body['open_on'] as String) : null,
          );
        case 403 when code != null && code.startsWith('DEVICE_'):
          throw MomenDeviceBlocked(code);
      }
      throw MomenApiException(res?.statusCode, code);
    }
  }

  // Devices ------------------------------------------------------------------

  /// Registers this install; `needsFamilyKey` is true for the first device.
  Future<({MomenDeviceInfo device, bool needsFamilyKey})> register({
    required String id,
    required AuthorLabel author,
    required String deviceKind,
    required Uint8List publicKey,
  }) => _guard(() async {
    final r = await dio.post(
      ApiPaths.momenDevices,
      data: {
        'id': id,
        'author_label': author.name,
        'device_kind': deviceKind,
        'public_key': base64.encode(publicKey),
      },
      options: await _opts(device: false),
    );
    final m = _map(r);
    return (
      device: MomenDeviceInfo.fromJson((m['device'] as Map).cast<String, dynamic>()),
      needsFamilyKey: m['needs_family_key'] as bool? ?? false,
    );
  });

  Future<List<MomenDeviceInfo>> devices() => _guard(() async {
    final r = await dio.get(ApiPaths.momenDevices, options: await _opts());
    return [for (final j in _list(r, 'devices')) MomenDeviceInfo.fromJson(j)];
  });

  Future<void> approve(String id, int keyVersion, Uint8List wrapped) => _guard(
    () async => dio.post(
      ApiPaths.momenDeviceApprove(id),
      data: {'key_version': keyVersion, 'wrapped_key': base64.encode(wrapped)},
      options: await _opts(),
    ),
  );

  Future<void> reject(String id) => _guard(
    () async => dio.post(ApiPaths.momenDeviceReject(id), options: await _opts()),
  );

  Future<void> removeDevice(String id) => _guard(
    () async => dio.delete(ApiPaths.momenDevice(id), options: await _opts()),
  );

  Future<void> setDriveAccount(Uint8List ct) => _guard(
    () async => dio.put(
      ApiPaths.momenDriveAccount,
      data: {'ct': base64.encode(ct)},
      options: await _opts(),
    ),
  );

  // Keys ---------------------------------------------------------------------

  Future<List<WrappedKey>> keys() => _guard(() async {
    final r = await dio.get(ApiPaths.momenKeys, options: await _opts());
    return [
      for (final j in _list(r, 'keys'))
        WrappedKey(
          j['key_version'] as int,
          Uint8List.fromList(base64.decode(j['wrapped_key'] as String)),
        ),
    ];
  });

  Future<void> putKeys(int keyVersion, Map<String, Uint8List> byDevice) => _guard(
    () async => dio.put(
      ApiPaths.momenKeys,
      data: {
        'key_version': keyVersion,
        'keys': [
          for (final e in byDevice.entries)
            {'device_id': e.key, 'wrapped_key': base64.encode(e.value)},
        ],
      },
      options: await _opts(),
    ),
  );

  Future<WrappedKey?> recovery() async {
    try {
      return await _guard(() async {
        final j = _map(await dio.get(ApiPaths.momenRecovery, options: await _opts()));
        return WrappedKey(
          j['key_version'] as int,
          Uint8List.fromList(base64.decode(j['wrapped_key'] as String)),
        );
      });
    } on MomenApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<void> putRecovery(int keyVersion, Uint8List wrapped) => _guard(
    () async => dio.put(
      ApiPaths.momenRecovery,
      data: {'key_version': keyVersion, 'wrapped_key': base64.encode(wrapped)},
      options: await _opts(),
    ),
  );

  // Records ------------------------------------------------------------------

  Future<PullPage> pull(int since, {int limit = 500}) => _guard(() async {
    final r = await dio.get(
      ApiPaths.momenRecords,
      queryParameters: {'since': since, 'limit': limit},
      options: await _opts(),
    );
    final m = _map(r);
    return PullPage(
      [for (final e in (m['records'] as List? ?? const [])) RemoteRecord.fromJson((e as Map).cast<String, dynamic>())],
      m['next_cursor'] as int? ?? since,
      m['has_more'] as bool? ?? false,
      m['full_resync'] as bool? ?? false,
    );
  });

  Future<RemoteRecord> put({
    required String id,
    required String childId,
    required String kind,
    required MomentTag? tag,
    required String? source,
    required DateTime momentDate,
    required Uint8List ciphertext,
    required Uint8List nonce,
    required int keyVersion,
    required int baseVersion,
  }) => _guard(() async {
    final r = await dio.put(
      ApiPaths.momenRecord(id),
      data: {
        'child_id': childId,
        'kind': kind,
        'tag': tag?.name,
        'source': source,
        'moment_date': dateOnly(momentDate),
        'ciphertext': base64.encode(ciphertext),
        'nonce': base64.encode(nonce),
        'key_version': keyVersion,
        'base_version': baseVersion,
      },
      options: await _opts(),
    );
    return RemoteRecord.fromJson(_map(r));
  });

  Future<void> deleteRecord(String id, int baseVersion) => _guard(
    () async => dio.delete(
      ApiPaths.momenRecord(id),
      queryParameters: {'base_version': baseVersion},
      options: await _opts(),
    ),
  );

  // Letters ------------------------------------------------------------------

  Future<void> lockLetter(String id, DateTime openOn, Uint8List wrapped, int keyVersion) =>
      _guard(
        () async => dio.put(
          ApiPaths.momenLetterLock(id),
          data: {
            'open_on': dateOnly(openOn),
            'wrapped_key': base64.encode(wrapped),
            'key_version': keyVersion,
          },
          options: await _opts(),
        ),
      );

  Future<({Uint8List wrapped, int keyVersion})> letterKey(String id) => _guard(() async {
    final m = _map(await dio.get(ApiPaths.momenLetterKey(id), options: await _opts()));
    return (
      wrapped: Uint8List.fromList(base64.decode(m['wrapped_key'] as String)),
      keyVersion: m['key_version'] as int? ?? 1,
    );
  });

  // Drive, heartbeat, settings, content, events ----------------------------

  Future<DriveLink?> driveLink() => _guard(() async {
    final d = _data(await dio.get(ApiPaths.momenDriveLink, options: await _opts()));
    return d is Map ? DriveLink.fromJson(d.cast<String, dynamic>()) : null;
  });

  Future<void> putDriveLink({
    required String folderId,
    String status = 'connected',
    DateTime? lastBackupAt,
    List<Map<String, dynamic>>? sharedWith,
  }) => _guard(
    () async => dio.put(
      ApiPaths.momenDriveLink,
      data: {
        'folder_id': folderId,
        'status': status,
        if (lastBackupAt != null) 'last_backup_at': lastBackupAt.toUtc().toIso8601String(),
        if (sharedWith != null) 'shared_with': sharedWith,
      },
      options: await _opts(),
    ),
  );

  Future<HeartbeatResult> heartbeat({
    required String result,
    required int pendingUploads,
    required String driveState,
    required DateTime syncedAt,
  }) => _guard(() async {
    final r = await dio.post(
      ApiPaths.momenHeartbeat,
      data: {
        'result': result,
        'pending_uploads': pendingUploads,
        'drive_state': driveState,
        'synced_at': syncedAt.toUtc().toIso8601String(),
      },
      options: await _opts(),
    );
    return HeartbeatResult(_map(r)['resync_requested'] as bool? ?? false);
  });

  Future<ChildSettings> settings(String childId) => _guard(() async =>
      ChildSettings.fromJson(_map(await dio.get(ApiPaths.momenSettings(childId), options: await _opts()))));

  Future<void> putSettings(
    String childId, {
    bool? remindersOn,
    bool? publicCheckOn,
    List<String>? hiddenEvents,
  }) => _guard(
    () async => dio.put(
      ApiPaths.momenSettings(childId),
      data: {
        'reminders_on': ?remindersOn,
        'public_check_on': ?publicCheckOn,
        'hidden_events': ?hiddenEvents,
      },
      options: await _opts(),
    ),
  );

  /// Returns null on 304 (the cached copy is current).
  Future<Map<String, dynamic>?> content({String? etag}) => _guard(() async {
    final r = await dio.get(
      ApiPaths.momenContent,
      options: await _opts(device: false, extra: {'If-None-Match': ?etag}),
    );
    if (r.statusCode == 304) return null;
    final m = _map(r);
    final header = r.headers.value('etag');
    return {...m, if (m['etag'] == null && header != null) 'etag': header};
  });

  Future<void> events(List<Map<String, dynamic>> events) => _guard(
    () async => dio.post(
      ApiPaths.momenEvents,
      data: {'events': events},
      options: await _opts(),
    ),
  );
}
