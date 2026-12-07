import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hunt_repository.dart';
import '../data/pp_api.dart';
import '../data/pp_family.dart';
import '../data/pp_models.dart';
import '../data/share_store.dart';
import '../ui/pp_strings.dart';

enum JoinPhase { code, preview, waiting, approved, declined }

class JoinState {
  final JoinPhase phase;
  final String digits;
  final PpPreview? preview;
  final String familyLabel;
  final String? shareId;
  final bool busy;
  final String? message;

  const JoinState({
    this.phase = JoinPhase.code,
    this.digits = '',
    this.preview,
    this.familyLabel = '',
    this.shareId,
    this.busy = false,
    this.message,
  });

  JoinState copyWith({
    JoinPhase? phase,
    String? digits,
    PpPreview? preview,
    String? familyLabel,
    String? shareId,
    bool? busy,
    String? Function()? message,
  }) => JoinState(
    phase: phase ?? this.phase,
    digits: digits ?? this.digits,
    preview: preview ?? this.preview,
    familyLabel: familyLabel ?? this.familyLabel,
    shareId: shareId ?? this.shareId,
    busy: busy ?? this.busy,
    message: message != null ? message() : this.message,
  );
}

class JoinCubit extends Cubit<JoinState> {
  static const pollEvery = Duration(seconds: 5);

  final PpApi api;
  final ShareStore shares;
  final PpFamilySource families;
  final ServerParentGate gate;

  String? _lookupToken;
  Timer? _poll;

  JoinCubit({
    required this.api,
    required this.shares,
    required this.families,
    required this.gate,
  }) : super(const JoinState());

  Future<void> load() async {
    final family = await families.load();
    if (!isClosed) {
      emit(state.copyWith(familyLabel: 'Keluarga ${family.nickname}'));
    }
  }

  void digit(int d) {
    if (state.phase != JoinPhase.code || state.digits.length >= 6) return;
    emit(state.copyWith(digits: '${state.digits}$d', message: () => null));
  }

  void backspace() {
    if (state.digits.isEmpty) return;
    emit(
      state.copyWith(
        digits: state.digits.substring(0, state.digits.length - 1),
        message: () => null,
      ),
    );
  }

  void setLabel(String label) => emit(state.copyWith(familyLabel: label));

  void _failed(PpApiError e) {
    AppLogger.warning('Join: ${e.code}', name: 'PpShare');
    final invalid = e.code == 'CODE_INVALID';
    emit(
      state.copyWith(
        phase: invalid ? JoinPhase.code : null,
        digits: invalid ? '' : null,
        message: () => switch (e.code) {
          'CODE_INVALID' => PpStrings.codeInvalid,
          'CODE_LOCKED' => PpStrings.codeLocked,
          'OFFLINE' => PpStrings.offline,
          'LABEL_FLAGGED' => PpStrings.labelFlagged,
          'VALIDATION_FAILED' => PpStrings.nameInvalid,
          'FEATURE_DISABLED' => 'Main bareng belum tersedia.',
          _ => PpStrings.generic,
        },
      ),
    );
  }

  Future<void> _gated(
    AskGate ask,
    Future<void> Function(String token) call,
  ) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true, message: () => null));
    try {
      await gate.run(ask, call);
    } on GateCancelled {
      // Nothing was sent.
    } on PpApiError catch (e) {
      if (!isClosed) _failed(e);
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  Future<void> lookup(AskGate ask) async {
    if (state.digits.length != 6) return;
    await _gated(ask, (token) async {
      final found = await api.lookup(state.digits, token);
      _lookupToken = found.lookupToken;
      emit(state.copyWith(phase: JoinPhase.preview, preview: found.preview));
    });
  }

  Future<void> join(AskGate ask) async {
    final token = _lookupToken;
    final label = state.familyLabel.trim();
    if (token == null || label.isEmpty || label.length > 30) {
      emit(state.copyWith(message: () => 'Isi nama keluarga dulu.'));
      return;
    }
    await _gated(ask, (gateToken) async {
      final share = await api.join(token, label, gateToken);
      emit(state.copyWith(phase: JoinPhase.waiting, shareId: share.shareId));
      _poll?.cancel();
      _poll = Timer.periodic(pollEvery, (_) => unawaited(check()));
    });
  }

  /// Has the other parent answered?
  Future<void> check() async {
    if (state.phase != JoinPhase.waiting) return;
    try {
      PpShareGuest? mine;
      for (final s in await api.received()) {
        if (s.shareId == state.shareId) mine = s;
      }
      if (isClosed || state.phase != JoinPhase.waiting) return;
      if (mine?.status == 'approved' && mine!.paused) {
        await shares.purge(state.shareId!);
        if (!isClosed) {
          emit(state.copyWith(message: () => PpStrings.sharedUpdating));
        }
      } else if (mine?.status == 'approved') {
        if (!await shares.download(api, state.shareId!) || isClosed) return;
        _poll?.cancel();
        emit(state.copyWith(phase: JoinPhase.approved, message: () => null));
      } else if (mine == null ||
          const ['declined', 'ended', 'revoked'].contains(mine.status)) {
        _poll?.cancel();
        emit(state.copyWith(phase: JoinPhase.declined));
      }
    } on PpApiError catch (e) {
      AppLogger.warning('Join poll: ${e.code}', name: 'PpShare');
    }
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }
}
