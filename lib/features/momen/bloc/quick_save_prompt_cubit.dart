import 'dart:convert';

import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Moments that may offer "add a photo" (design R3). Only
/// [QuickSaveEvent.measurementSaved] is emitted in this change.
sealed class QuickSaveEvent {
  const QuickSaveEvent();

  /// Key that makes an event show at most once, ever.
  String get key;

  /// Source name used by analytics.
  String get source;

  const factory QuickSaveEvent.measurementSaved(String measurementId, DateTime measuredOn, String summary) =
      MeasurementSaved;
  const factory QuickSaveEvent.milestoneTicked(String label) = MilestoneTicked;
  const factory QuickSaveEvent.mpasiFirstFood(String food) = MpasiFirstFood;
}

class MeasurementSaved extends QuickSaveEvent {
  final String measurementId;
  final DateTime measuredOn;

  /// "7,1 kg · 65 cm"
  final String summary;
  const MeasurementSaved(this.measurementId, this.measuredOn, this.summary);

  @override
  String get key => 'ukur:$measurementId';
  @override
  String get source => 'measurement';
}

class MilestoneTicked extends QuickSaveEvent {
  final String label;
  const MilestoneTicked(this.label);

  @override
  String get key => 'mil:$label';
  @override
  String get source => 'milestone';
}

class MpasiFirstFood extends QuickSaveEvent {
  final String food;
  const MpasiFirstFood(this.food);

  @override
  String get key => 'mpasi:$food';
  @override
  String get source => 'mpasi';
}

/// Decides whether the quick-save sheet shows: Momen on and set up, one
/// sheet per app session, never twice for the same event.
class QuickSavePromptCubit extends Cubit<bool> {
  static const seenKey = 'quick_save_seen';
  static const keep = 200;

  final MomenRepository repo;
  final bool Function() enabled;
  final bool Function() ready;
  final MomenEventQueue events;

  bool _shownThisSession = false;

  QuickSavePromptCubit({
    required this.repo,
    required this.enabled,
    required this.ready,
    required this.events,
  }) : super(false);

  /// True when the sheet should be shown now; marks the event as seen.
  Future<bool> offer(QuickSaveEvent event) async {
    if (!enabled() || !ready() || _shownThisSession) return false;
    final seen = <String>[
      for (final e in jsonDecode(await repo.kv(seenKey) ?? '[]') as List) '$e',
    ];
    if (seen.contains(event.key)) return false;
    _shownThisSession = true;
    seen.add(event.key);
    await repo.setKv(seenKey, jsonEncode(seen.length > keep ? seen.sublist(seen.length - keep) : seen));
    return true;
  }

  Future<void> report(QuickSaveEvent event, String action) =>
      events.add('quick_save', {'src': event.source, 'action': action});
}
