import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hunt_repository.dart';
import '../data/pp_api.dart';
import '../data/pp_family.dart';
import '../data/pp_models.dart';
import '../data/share_store.dart';
import '../domain/clue_filter.dart';
import '../domain/hunt.dart';
import '../ui/pp_strings.dart';

class ShareState {
  final bool loading;
  final bool missing;
  final Hunt? hunt;
  final PpFamily family;
  final bool showNickname;

  /// What the on-phone filter would hold for review, in words.
  final List<String> warnings;

  /// Live shares of this hunt.
  final List<PpShareOwner> shares;
  final List<PpFamilyLink> links;

  /// The last share of this hunt ended unreviewed: offer to share again.
  final bool reviewExpired;

  /// The code of the share just made or renewed; the server gives it once.
  final String? code;
  final String? codeShareId;
  final DateTime? codeExpiresAt;
  final bool busy;
  final String? message;

  const ShareState({
    this.loading = true,
    this.missing = false,
    this.hunt,
    this.family = const PpFamily(),
    this.showNickname = true,
    this.warnings = const [],
    this.shares = const [],
    this.links = const [],
    this.reviewExpired = false,
    this.code,
    this.codeShareId,
    this.codeExpiresAt,
    this.busy = false,
    this.message,
  });

  bool get hasVoice => hunt?.clues.any((c) => c.hasVoice) == true;

  /// The share a code or a direct send applies to.
  PpShareOwner? get active {
    for (final s in shares) {
      if (s.status == 'active') return s;
    }
    return null;
  }

  bool get pendingReview => shares.any((s) => s.status == 'pending_review');

  ShareState copyWith({
    bool? loading,
    bool? missing,
    Hunt? hunt,
    PpFamily? family,
    bool? showNickname,
    List<String>? warnings,
    List<PpShareOwner>? shares,
    List<PpFamilyLink>? links,
    bool? reviewExpired,
    String? Function()? code,
    String? codeShareId,
    DateTime? codeExpiresAt,
    bool? busy,
    String? Function()? message,
  }) => ShareState(
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    hunt: hunt ?? this.hunt,
    family: family ?? this.family,
    showNickname: showNickname ?? this.showNickname,
    warnings: warnings ?? this.warnings,
    shares: shares ?? this.shares,
    links: links ?? this.links,
    reviewExpired: reviewExpired ?? this.reviewExpired,
    code: code != null ? code() : this.code,
    codeShareId: codeShareId ?? this.codeShareId,
    codeExpiresAt: codeExpiresAt ?? this.codeExpiresAt,
    busy: busy ?? this.busy,
    message: message != null ? message() : this.message,
  );
}

class ShareCubit extends Cubit<ShareState> {
  final String huntId;
  final PpApi api;
  final HuntRepository hunts;
  final PpFamilySource families;
  final ServerParentGate gate;
  final Future<ClueFilter> Function() filter;

  /// Received hunts on this phone, which removing a family can end.
  final ShareStore? shares;

  ShareCubit({
    required this.huntId,
    required this.api,
    required this.hunts,
    required this.families,
    required this.gate,
    Future<ClueFilter> Function()? filter,
    this.shares,
  }) : filter = filter ?? ClueFilter.load,
       super(const ShareState());

  Future<void> load() async {
    final family = await families.load();
    var hunt = (await hunts.get(huntId))?.hunt;
    if (hunt == null) {
      // Opened from a notification for a hunt made on another phone.
      try {
        hunt = await hunts.fetch(huntId);
      } on PpApiError catch (e) {
        AppLogger.warning('Share hunt: ${e.code}', name: 'PpShare');
      }
    }
    if (isClosed) return;
    if (hunt == null) {
      emit(state.copyWith(loading: false, missing: true));
      return;
    }
    final words = await filter();
    final warnings = <String>[];
    void check(String what, String text) {
      for (final reason in words.check(text)) {
        warnings.add('$what: ${PpStrings.filterReason(reason)}.');
      }
    }

    check('Judul', hunt.title);
    for (final c in hunt.clues) {
      check('Petunjuk ${c.position}', c.body);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        loading: false,
        hunt: hunt,
        family: family,
        warnings: warnings,
      ),
    );
    await refresh();
  }

  Future<void> refresh() async {
    try {
      // Newest first, live ones before closed ones.
      final mine = [
        for (final s in await api.shares())
          if (s.huntId == huntId) s,
      ];
      final links = await api.familyLinks();
      if (isClosed) return;
      emit(
        state.copyWith(
          shares: [
            for (final s in mine)
              if (s.live) s,
          ],
          reviewExpired: mine.isNotEmpty && mine.first.neverReviewed,
          links: links,
        ),
      );
    } on PpApiError catch (e) {
      if (!isClosed) _failed(e);
    }
  }

  void setShowNickname(bool value) => emit(state.copyWith(showNickname: value));

  void _failed(PpApiError e) {
    AppLogger.warning('Share: ${e.code}', name: 'PpShare');
    emit(
      state.copyWith(
        message: () => switch (e.code) {
          'OFFLINE' => PpStrings.offline,
          'LABEL_FLAGGED' => PpStrings.labelFlagged,
          'VALIDATION_FAILED' => PpStrings.nameInvalid,
          'RATE_LIMITED' => 'Sudah terlalu sering hari ini. Coba lagi besok.',
          'SHARE_LIMIT' => 'Perburuan ini sudah dibagikan 3 kali.',
          'SHARE_FULL' => 'Sudah ada 5 keluarga.',
          'ALREADY_MEMBER' => 'Keluarga ini sudah diundang.',
          'HUNT_NOT_READY' => 'Perburuan belum siap dimainkan.',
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
      await refresh();
    } on GateCancelled {
      // Nothing changed.
    } on PpApiError catch (e) {
      if (!isClosed) _failed(e);
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  void _showCode(String shareId, String? code, DateTime? expires) => emit(
    state.copyWith(
      code: () => code,
      codeShareId: shareId,
      codeExpiresAt: expires,
    ),
  );

  Future<void> create(AskGate ask) => _gated(ask, (token) async {
    final share = await api.createShare(
      huntId,
      showNickname: state.showNickname,
      nickname: state.showNickname ? state.family.nickname : null,
      gate: token,
    );
    _showCode(share.id, share.code, share.codeExpiresAt);
  });

  Future<void> newCode(String shareId, AskGate ask) =>
      _gated(ask, (token) async {
        final (code, expires) = await api.newCode(shareId, token);
        _showCode(shareId, code, expires);
      });

  Future<void> send(PpFamilyLink link, AskGate ask) =>
      _gated(ask, (token) async {
        var share = state.active;
        if (share == null) {
          share = await api.createShare(
            huntId,
            showNickname: state.showNickname,
            nickname: state.showNickname ? state.family.nickname : null,
            gate: token,
          );
          _showCode(share.id, share.code, share.codeExpiresAt);
          // Held for review: nothing to send yet.
          if (share.status != 'active') return;
        }
        await api.invite(share.id, link.id, token);
        emit(state.copyWith(message: () => 'Terkirim ke ${link.label}.'));
      });

  Future<void> decide(
    String shareId,
    String memberId, {
    required bool approve,
    required AskGate ask,
  }) => _gated(
    ask,
    (token) =>
        api.decideMember(shareId, memberId, approve: approve, gate: token),
  );

  Future<void> revoke(String shareId, AskGate ask) =>
      _gated(ask, (token) async {
        await api.revokeShare(shareId, token);
        if (shareId == state.codeShareId) {
          emit(state.copyWith(code: () => null));
        }
      });

  /// Removing a family also ends access to each other's hunts, so the copies
  /// on this phone are checked again.
  Future<void> removeLink(PpFamilyLink link, AskGate ask) =>
      _gated(ask, (token) async {
        await api.deleteFamilyLink(link.id, token);
        try {
          await shares?.reconcile(await api.received());
        } on PpApiError catch (e) {
          // The next hub open checks again.
          AppLogger.warning('Received check: ${e.code}', name: 'PpShare');
        }
      });
}
