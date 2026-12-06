import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/crypto/pin_backup.dart';
import 'package:arunika_app/features/momen/crypto/recovery_code.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum MomenSetupStep {
  loading,
  needsAuthor,
  showRecovery,
  waitingApproval,
  ready,
  failed,
}

class MomenSetupState extends Equatable {
  final MomenSetupStep step;
  final bool busy;

  /// A user-facing message for the current step ("Kode pemulihan tidak cocok").
  final String? message;
  final List<String> recoveryWords;
  final AuthorLabel? author;

  const MomenSetupState({
    this.step = MomenSetupStep.loading,
    this.busy = false,
    this.message,
    this.recoveryWords = const [],
    this.author,
  });

  MomenSetupState copyWith({
    MomenSetupStep? step,
    bool? busy,
    String? message,
    List<String>? recoveryWords,
    AuthorLabel? author,
    bool clearMessage = false,
  }) => MomenSetupState(
    step: step ?? this.step,
    busy: busy ?? this.busy,
    message: clearMessage ? null : (message ?? this.message),
    recoveryWords: recoveryWords ?? this.recoveryWords,
    author: author ?? this.author,
  );

  @override
  List<Object?> get props => [step, busy, message, recoveryWords, author];
}

/// First-run setup: author label, device registration, family key, recovery
/// code, waiting for approval and recovery (design D2, D3).
class MomenSetupCubit extends Cubit<MomenSetupState> {
  static const wrongCode = 'Kode pemulihan tidak cocok';
  static const recoveryConfirmedKey = 'recovery_confirmed';

  final MomenApi api;
  final MomenKeyring keyring;
  final MomenCrypto crypto;
  final MomenRepository repo;
  final MomenSyncController sync;
  final Future<RecoveryCode> Function() recoveryCode;
  final DriveBackup? drive;
  final String deviceKind;
  final Duration pollEvery;
  final PinBackup _pin;

  Timer? _poll;

  MomenSetupCubit({
    required this.api,
    required this.keyring,
    required this.crypto,
    required this.repo,
    required this.sync,
    Future<RecoveryCode> Function()? recoveryCode,
    this.drive,
    this.deviceKind = 'phone',
    this.pollEvery = const Duration(seconds: 10),
    PinBackup? pinBackup,
  }) : recoveryCode = recoveryCode ?? RecoveryCode.load,
       _pin = pinBackup ?? PinBackup(crypto),
       super(const MomenSetupState());

  Future<void> init() async {
    final author = await keyring.authorLabel();
    if (author == null) {
      emit(const MomenSetupState(step: MomenSetupStep.needsAuthor));
      return;
    }
    emit(MomenSetupState(step: MomenSetupStep.loading, author: author));
    if (await keyring.hasKeys()) {
      _ready();
      return;
    }
    await _register(author);
  }

  Future<void> chooseAuthor(AuthorLabel label) async {
    await keyring.setAuthorLabel(label);
    emit(MomenSetupState(step: MomenSetupStep.loading, author: label));
    await _register(label);
  }

  void _ready() {
    _poll?.cancel();
    emit(state.copyWith(step: MomenSetupStep.ready, busy: false, clearMessage: true));
    sync.start();
  }

  Future<void> _register(AuthorLabel author) async {
    try {
      final pair = await keyring.deviceKeyPair();
      final res = await api.register(
        id: await keyring.deviceId(),
        author: author,
        deviceKind: deviceKind,
        publicKey: pair.publicKey,
      );
      if (res.device.trusted && res.needsFamilyKey) {
        await _bootstrap(pair.publicKey);
      } else if (res.device.trusted) {
        await sync.refreshKeys();
        if (await keyring.hasKeys()) {
          _ready();
        } else {
          _waiting();
        }
      } else {
        _waiting();
      }
    } on MomenDeviceBlocked {
      emit(state.copyWith(step: MomenSetupStep.failed, message: 'Perangkat ini dicabut aksesnya.'));
    } catch (e, st) {
      AppLogger.error('Momen setup failed', name: 'Momen', error: e, stackTrace: st);
      emit(state.copyWith(step: MomenSetupStep.failed, message: 'Belum bisa tersambung. Coba lagi.'));
    }
  }

  /// First device of the account: creates the family key and the recovery code.
  Future<void> _bootstrap(Uint8List publicKey) async {
    final key = await keyring.keyFor(1) ?? crypto.newFamilyKey();
    await keyring.putFamilyKey(1, key);
    await api.putKeys(1, {await keyring.deviceId(): await crypto.sealToDevice(key, 1, publicKey)});
    final code = await recoveryCode();
    final (entropy, words) = code.generate();
    final secret = await RecoveryCode.secretKey(entropy);
    await api.putRecovery(1, await crypto.wrapFamilyKeyWithSecret(secret, key, 1));
    await repo.setKv(recoveryConfirmedKey, '0');
    emit(state.copyWith(step: MomenSetupStep.showRecovery, recoveryWords: words, clearMessage: true));
  }

  /// "Lanjut" after the code was saved.
  Future<void> confirmRecoverySaved() async {
    await repo.setKv(recoveryConfirmedKey, '1');
    emit(state.copyWith(recoveryWords: const []));
    _ready();
  }

  /// "Lanjut" without the box ticked is blocked by the screen; this keeps the
  /// reminder on the storage screen when someone leaves early.
  void leaveRecoveryUnconfirmed() {
    emit(state.copyWith(recoveryWords: const []));
    _ready();
  }

  void _waiting() {
    emit(state.copyWith(step: MomenSetupStep.waitingApproval, busy: false, clearMessage: true));
    _poll?.cancel();
    _poll = Timer.periodic(pollEvery, (_) => checkApproval());
  }

  /// Polls `GET /momen/keys`; opens the keys once another phone approved.
  Future<void> checkApproval() async {
    if (state.step != MomenSetupStep.waitingApproval || isClosed) return;
    try {
      await sync.refreshKeys();
      if (await keyring.hasKeys()) _ready();
    } on MomenDeviceBlocked {
      _poll?.cancel();
      emit(state.copyWith(step: MomenSetupStep.failed, message: 'Perangkat ini ditolak.'));
    } catch (_) {}
  }

  Future<void> _adopt(Uint8List family, int version) async {
    await keyring.putFamilyKey(version, family);
    final pair = await keyring.deviceKeyPair();
    await api.putKeys(version, {
      await keyring.deviceId(): await crypto.sealToDevice(family, version, pair.publicKey),
    });
  }

  /// Recovery with the 24 words.
  Future<bool> recoverWithCode(String words) async {
    emit(state.copyWith(busy: true, clearMessage: true));
    try {
      final entropy = (await recoveryCode()).parse(words);
      final rec = await api.recovery();
      if (rec == null) {
        emit(state.copyWith(busy: false, message: wrongCode));
        return false;
      }
      final family = await crypto.unwrapFamilyKeyWithSecret(
        await RecoveryCode.secretKey(entropy),
        rec.wrapped,
        rec.keyVersion,
      );
      await _adopt(family, rec.keyVersion);
      await repo.setKv(recoveryConfirmedKey, '1');
      _ready();
      return true;
    } on RecoveryCodeException {
      emit(state.copyWith(busy: false, message: wrongCode));
    } on MomenCryptoException {
      emit(state.copyWith(busy: false, message: wrongCode));
    } catch (_) {
      emit(state.copyWith(busy: false, message: 'Belum bisa tersambung. Coba lagi.'));
    }
    return false;
  }

  /// Recovery with the PIN Momen from the Drive `appDataFolder`.
  Future<bool> recoverWithPin(String pin) async {
    final d = drive;
    if (d == null) return false;
    emit(state.copyWith(busy: true, clearMessage: true));
    try {
      final json = await d.readKeyBackup();
      if (json == null) {
        emit(state.copyWith(busy: false, message: 'Cadangan kunci tidak ditemukan di Google Drive ini.'));
        return false;
      }
      final out = await _pin.unwrap(pin, json);
      await _adopt(out.key, out.keyVersion);
      _ready();
      return true;
    } on MomenCryptoException {
      emit(state.copyWith(busy: false, message: 'PIN Momen tidak cocok'));
    } catch (_) {
      emit(state.copyWith(busy: false, message: 'Belum bisa membaca Google Drive. Coba lagi.'));
    }
    return false;
  }

  /// Creates the PIN Momen backup in Drive (storage screen).
  Future<void> createPinBackup(String pin) async {
    final v = await keyring.currentVersion();
    final key = v == null ? null : await keyring.keyFor(v);
    if (v == null || key == null || drive == null) return;
    await drive!.saveKeyBackup(await _pin.wrap(pin, key, v));
  }

  /// Approves a pending phone: wraps the family key for its public key.
  Future<void> approve(MomenDeviceInfo device) async {
    final v = await keyring.currentVersion();
    final key = v == null ? null : await keyring.keyFor(v);
    final pk = device.publicKey;
    if (v == null || key == null || pk == null) return;
    await api.approve(device.id, v, await crypto.sealToDevice(key, v, pk));
  }

  Future<void> reject(MomenDeviceInfo device) => api.reject(device.id);

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }
}

/// Phones waiting for approval, filled by the sync controller after each run.
class PendingDevices extends ValueNotifier<List<MomenDeviceInfo>> {
  PendingDevices() : super(const []);
}
