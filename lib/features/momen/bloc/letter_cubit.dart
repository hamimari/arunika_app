import 'dart:async';
import 'dart:convert';

import 'package:arunika_app/core/utils/uuid.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LetterState extends Equatable {
  final bool loaded;
  final MomenChild? child;
  final AuthorLabel? me;
  final List<Moment> letters;
  final int rev;

  const LetterState({this.loaded = false, this.child, this.me, this.letters = const [], this.rev = 0});

  @override
  List<Object?> get props => [loaded, child?.id, me, letters.map((l) => l.id).toList(), rev];
}

/// What opening a letter gave.
sealed class LetterOpen {
  const LetterOpen();
}

class LetterOpened extends LetterOpen {
  final String text;
  final List<MediaInfo> media;
  const LetterOpened(this.text, this.media);
}

class LetterStillSealed extends LetterOpen {
  final DateTime openOn;
  const LetterStillSealed(this.openOn);
}

class LetterUnavailable extends LetterOpen {
  const LetterUnavailable();
}

class LetterCubit extends Cubit<LetterState> {
  static const maxText = 5000;

  final MomenRepository repo;
  final MomenApi api;
  final MomenKeyring keyring;
  final MomenCrypto crypto;
  final MomenEventQueue events;
  final Future<MomenChild?> Function() _child;
  final DateTime Function() _now;
  StreamSubscription<void>? _sub;

  LetterCubit({
    required this.repo,
    required this.api,
    required this.keyring,
    required this.crypto,
    required this.events,
    Future<MomenChild?> Function()? child,
    DateTime Function()? now,
  }) : _child = child ?? MomenChild.first,
       _now = now ?? DateTime.now,
       super(const LetterState()) {
    _sub = repo.changes.listen((_) => load());
  }

  DateTime get today => MomenAge.day(_now());

  Future<void> load() async {
    final child = await _child();
    if (child == null || isClosed) return;
    final letters = await repo.letters(child.id);
    if (isClosed) return;
    emit(LetterState(loaded: true, child: child, me: await keyring.authorLabel(), letters: letters, rev: state.rev + 1));
  }

  /// The date a letter opens for each rule; null when it is not after today.
  DateTime? openDateFor(String rule, DateTime birth) {
    final years = switch (rule) { 'age1' => 1, 'age5' => 5, 'age17' => 17, _ => null };
    if (years == null) return null;
    final d = MomenAge.anniversary(birth, years * 12);
    return d.isAfter(today) ? d : null;
  }

  static String defaultTitle(String name, String rule, DateTime openOn, DateTime birth) {
    switch (rule) {
      case 'age1':
        return 'Untuk $name di ulang tahun pertama';
      case 'age5':
        return 'Untuk $name di usia 5 tahun';
      case 'age17':
        return 'Untuk $name di usia 17 tahun';
      default:
        return 'Untuk $name pada ${MomenAge.dateLabel(openOn)}';
    }
  }

  /// "7 bulan lagi" / "12 hari lagi" until [openOn].
  String untilLabel(DateTime openOn) {
    final a = MomenAge.of(today, openOn);
    if (!openOn.isAfter(today)) return 'sudah bisa dibuka';
    if (a.months == 0) return '${a.totalDays} hari lagi';
    if (a.months >= 24) return '${a.months ~/ 12} tahun lagi';
    return '${a.months} bulan lagi';
  }

  /// Seals a letter: random letter key, sealed body inside the envelope, lock
  /// queued for when the record is on the server.
  Future<Moment> seal({
    required String title,
    required String text,
    required String rule,
    required DateTime openOn,
    List<MediaInfo> media = const [],
  }) async {
    final child = state.child ?? await _child();
    final own = await keyring.authorLabel() ?? AuthorLabel.bunda;
    final version = await keyring.currentVersion();
    final family = version == null ? null : await keyring.keyFor(version);
    if (child == null || version == null || family == null) throw StateError('Momen is not set up');
    final id = uuidV4();
    final letterKey = crypto.newLetterKey();
    final sealed = await crypto.encryptLetterBody(
      letterKey,
      id,
      jsonEncode({'text': text, 'media': [for (final m in media) m.toJson()]}),
    );
    final now = _now();
    final envelope = LetterEnvelope(
      title: title.trim(),
      authorLabel: own,
      writtenAt: now,
      openRule: rule,
      openOn: MomenAge.day(openOn),
      sealed: sealed,
    );
    final letter = Moment(
      id: id,
      childId: child.id,
      kind: 'letter',
      source: 'letter',
      momentDate: MomenAge.day(now),
      letter: envelope,
      updatedAt: now,
    );
    await keyring.putLetterKey(id, letterKey);
    final wrapped = await crypto.wrapLetterKey(family, id, letterKey);
    await repo.setKv('letter_lock:$id', jsonEncode({
      'open_on': dateOnly(envelope.openOn),
      'wrapped_key': base64.encode(wrapped),
      'key_version': version,
    }));
    await repo.save(letter);
    await events.add('letter_sealed');
    return letter;
  }

  /// Opens a letter if this device may: the writer's label any time, anyone
  /// from the open date; else the envelope only.
  Future<LetterOpen> open(Moment letter) async {
    final env = letter.letter!;
    final me = await keyring.authorLabel();
    final isWriter = me == env.authorLabel;
    final released = !env.openOn.isAfter(today);
    if (!isWriter && !released) return LetterStillSealed(env.openOn);
    try {
      var key = await keyring.letterKey(letter.id);
      if (key == null) {
        final res = await api.letterKey(letter.id);
        final family = await keyring.keyFor(res.keyVersion);
        if (family == null) return const LetterUnavailable();
        key = await crypto.unwrapLetterKey(family, letter.id, res.wrapped);
        await keyring.putLetterKey(letter.id, key);
      }
      final json = jsonDecode(await crypto.decryptLetterBody(key, letter.id, env.sealed)) as Map<String, dynamic>;
      return LetterOpened(
        json['text'] as String? ?? '',
        [for (final m in (json['media'] as List? ?? const [])) MediaInfo.fromJson((m as Map).cast())],
      );
    } on LetterSealed catch (e) {
      return LetterStillSealed(e.openOn ?? env.openOn);
    } on MomenCryptoException {
      return const LetterUnavailable();
    } catch (_) {
      return const LetterUnavailable();
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
