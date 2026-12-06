import 'dart:async';

import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/crypto/pin_backup.dart';
import 'package:arunika_app/features/momen/crypto/recovery_code.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class StorageChild extends Equatable {
  final String id;
  final String name;
  final int moments;
  final ChildSettings settings;
  const StorageChild(this.id, this.name, this.moments, this.settings);

  @override
  List<Object?> get props => [id, name, moments, settings.remindersOn, settings.publicCheckOn, settings.hiddenEvents];
}

class StorageState extends Equatable {
  final bool loaded;
  final bool busy;
  final int bytes;
  final bool driveConnected;
  final String? email;
  final DateTime? lastBackup;
  final bool wifiOnly;
  final bool hasKeyBackup;
  final bool recoveryConfirmed;
  final bool kabari;
  final List<StorageChild> children;
  final List<MomenDeviceInfo> devices;
  final String? myDeviceId;
  final int pendingUploads;
  final String? message;
  final int rev;

  const StorageState({
    this.loaded = false,
    this.busy = false,
    this.bytes = 0,
    this.driveConnected = false,
    this.email,
    this.lastBackup,
    this.wifiOnly = true,
    this.hasKeyBackup = false,
    this.recoveryConfirmed = true,
    this.kabari = false,
    this.children = const [],
    this.devices = const [],
    this.myDeviceId,
    this.pendingUploads = 0,
    this.message,
    this.rev = 0,
  });

  StorageState copyWith({bool? busy, String? message, bool clearMessage = false, bool? wifiOnly, bool? kabari}) => StorageState(
    loaded: loaded,
    busy: busy ?? this.busy,
    bytes: bytes,
    driveConnected: driveConnected,
    email: email,
    lastBackup: lastBackup,
    wifiOnly: wifiOnly ?? this.wifiOnly,
    hasKeyBackup: hasKeyBackup,
    recoveryConfirmed: recoveryConfirmed,
    kabari: kabari ?? this.kabari,
    children: children,
    devices: devices,
    myDeviceId: myDeviceId,
    pendingUploads: pendingUploads,
    message: clearMessage ? null : (message ?? this.message),
    rev: rev + 1,
  );

  @override
  List<Object?> get props => [loaded, busy, bytes, driveConnected, email, lastBackup, wifiOnly, hasKeyBackup, recoveryConfirmed, kabari, children, devices.map((d) => '${d.id}${d.status}${d.pendingUploads}').toList(), message, rev];
}

/// Storage and settings of Momen (design MtPenyimpanan).
class DriveConnectCubit extends Cubit<StorageState> {
  static const kabariKey = 'kabari';

  final MomenRepository repo;
  final MomenApi api;
  final DriveAuth auth;
  final DriveBackup drive;
  final MomenKeyring keyring;
  final MomenCrypto crypto;
  final MomenSyncController sync;
  final MomenEventQueue events;
  final PinBackup _pin;

  DriveConnectCubit({
    required this.repo,
    required this.api,
    required this.auth,
    required this.drive,
    required this.keyring,
    required this.crypto,
    required this.sync,
    required this.events,
    PinBackup? pinBackup,
  }) : _pin = pinBackup ?? PinBackup(crypto),
       super(const StorageState());

  Future<void> load() async {
    final counts = await repo.countByChild();
    final profile = await LocalProfileStorage.get();
    final kids = <StorageChild>[];
    for (final c in profile?.children ?? const []) {
      final n = counts[c.id] ?? 0;
      if (n == 0 && c.id != profile!.children.first.id) continue;
      ChildSettings settings = const ChildSettings();
      try {
        settings = await api.settings(c.id);
      } catch (_) {}
      kids.add(StorageChild(c.id, c.name, n, settings));
    }
    var devices = <MomenDeviceInfo>[];
    try {
      devices = await api.devices();
    } catch (_) {}
    final connected = await auth.isConnected();
    final last = connected ? await drive.lastBackupAt() : null;
    var keyBackup = false;
    if (connected) keyBackup = await drive.hasKeyBackup();
    if (isClosed) return;
    emit(StorageState(
      loaded: true,
      bytes: await repo.mediaBytes(),
      driveConnected: connected,
      email: await auth.email(),
      lastBackup: last,
      wifiOnly: await DriveBackup.wifiOnly(),
      hasKeyBackup: keyBackup,
      recoveryConfirmed: (await repo.kv('recovery_confirmed')) != '0',
      kabari: await repo.kv(kabariKey) != null,
      children: kids,
      devices: devices,
      myDeviceId: await keyring.deviceId(),
      pendingUploads: await repo.pendingCount('drive_upload'),
      rev: state.rev + 1,
    ));
  }

  /// After the consent dialog.
  Future<void> connect() async {
    emit(state.copyWith(busy: true, clearMessage: true));
    try {
      final email = await auth.connect();
      if (email != null) {
        await drive.publishAccount(email);
        await events.add('drive_connected');
        sync.run();
      }
    } catch (_) {
      emit(state.copyWith(message: 'Google Drive belum bisa disambungkan. Coba lagi.'));
    }
    await load();
    emit(state.copyWith(busy: false));
  }

  Future<void> disconnect() async {
    await auth.disconnect();
    await drive.forgetLocalState();
    await events.add('drive_disconnected');
    await load();
  }

  Future<void> setWifiOnly(bool v) async {
    await DriveBackup.setWifiOnly(v);
    emit(state.copyWith(wifiOnly: v));
  }

  Future<void> setSettings(String childId, {bool? remindersOn, bool? publicCheckOn, List<String>? hiddenEvents}) async {
    try {
      await api.putSettings(childId, remindersOn: remindersOn, publicCheckOn: publicCheckOn, hiddenEvents: hiddenEvents);
    } catch (_) {
      emit(state.copyWith(message: 'Pengaturan belum tersimpan. Coba lagi.'));
    }
    await load();
  }

  Future<void> removeDevice(String id) async {
    try {
      await api.removeDevice(id);
    } catch (_) {
      emit(state.copyWith(message: 'HP belum bisa dihapus. Coba lagi.'));
    }
    await load();
  }

  Future<void> createPin(String pin) async {
    final v = await keyring.currentVersion();
    final key = v == null ? null : await keyring.keyFor(v);
    if (v == null || key == null) return;
    emit(state.copyWith(busy: true));
    try {
      await drive.saveKeyBackup(await _pin.wrap(pin, key, v));
    } catch (_) {
      emit(state.copyWith(busy: false, message: 'PIN Momen belum tersimpan. Coba lagi.'));
      return;
    }
    await load();
  }

  /// A new recovery code replaces the old one on the server.
  Future<List<String>> newRecoveryCode() async {
    final v = await keyring.currentVersion();
    final key = v == null ? null : await keyring.keyFor(v);
    if (v == null || key == null) return const [];
    final code = await RecoveryCode.load();
    final (entropy, words) = code.generate();
    await api.putRecovery(v, await crypto.wrapFamilyKeyWithSecret(await RecoveryCode.secretKey(entropy), key, v));
    await repo.setKv('recovery_confirmed', '0');
    await load();
    return words;
  }

  Future<void> confirmRecoverySaved() async {
    await repo.setKv('recovery_confirmed', '1');
    await load();
  }

  /// "Kabari saya" for Album Keluarga: said once.
  Future<void> kabari() async {
    if (state.kabari) return;
    await repo.setKv(kabariKey, '1');
    await events.add('kabari_saya');
    emit(state.copyWith(kabari: true));
  }
}
