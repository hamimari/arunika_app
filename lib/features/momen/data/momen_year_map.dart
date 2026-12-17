import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';

enum StopState { past, now, future }

/// One moment on the map, with its files.
class MapMoment {
  final Moment moment;
  final List<MomentMedia> media;
  const MapMoment(this.moment, [this.media = const []]);

  bool get locked => moment.body?.locked ?? false;

  /// The photo a pin may show: none for a locked moment.
  MomentMedia? get photo =>
      locked ? null : media.where((x) => x.kind == 'photo').firstOrNull;
}

/// A letter on the map: sealed until [openOn], then a faded open envelope on
/// the month it opened (PRD R9.11). Nothing else of the letter is read.
class MapLetter {
  final String id;
  final DateTime openOn;
  final bool sealed;
  const MapLetter(this.id, this.openOn, {required this.sealed});
}

/// One stone of the path: a month of age.
class MapStop {
  /// 0 (birth or the last birthday) to 11.
  final int index;

  /// Completed months of age.
  final int months;
  final DateTime start;
  final DateTime end;
  final StopState state;

  /// Oldest first.
  final List<MapMoment> entries;
  final List<String> flags;

  /// Letters that open (or opened) in this month.
  final List<MapLetter> letters;

  const MapStop({
    required this.index,
    required this.months,
    required this.start,
    required this.end,
    required this.state,
    this.entries = const [],
    this.flags = const [],
    this.letters = const [],
  });

  bool get onlyLocked => entries.isNotEmpty && entries.every((e) => e.locked);

  /// The moment on the pin: the monthly photo, else the earliest one with a
  /// photo, else the earliest unlocked one.
  MapMoment? get cover {
    final open = entries.where((e) => !e.locked);
    return open
            .where((e) => e.moment.tag == MomentTag.bulanan && e.photo != null)
            .firstOrNull ??
        open.where((e) => e.photo != null).firstOrNull ??
        open.firstOrNull ??
        entries.firstOrNull;
  }
}

/// The map of one year of age (PRD R9).
class YearMap {
  /// Stones per year; the 12th month leads to the end landmark.
  static const stones = 12;

  /// Last year of age with a map (RFC: Tahun 1 to 8).
  static const lastYear = 8;

  final int year;
  final int maxYear;
  final List<MapStop> stops;

  /// Letters still sealed, in every year: the number on the post box.
  final int sealedLetters;

  /// Letters already opened, in every year.
  final int openedLetters;
  const YearMap(
    this.year,
    this.maxYear,
    this.stops, {
    this.sealedLetters = 0,
    this.openedLetters = 0,
  });

  /// Past the last year there is no map and Momen shows the list (PRD R9.12).
  static bool beyondMaps(DateTime birth, DateTime today) =>
      MomenAge.of(birth, today).months ~/ stones >= lastYear;

  MapStop? get current =>
      stops.where((s) => s.state == StopState.now).firstOrNull;

  /// [year] defaults to the child's current year and is clamped to the years
  /// the child has lived.
  factory YearMap.build({
    required DateTime birth,
    required DateTime today,
    int? year,
    List<Moment> moments = const [],
    List<Moment> letters = const [],
    Map<String, List<MomentMedia>> media = const {},
    List<MomenEventDef> events = const [],
    Set<String> hiddenEvents = const {},
  }) {
    final age = MomenAge.of(birth, today).months;
    final maxYear = (age ~/ stones + 1).clamp(1, lastYear);
    final y = (year ?? maxYear).clamp(1, maxYear);
    final first = (y - 1) * stones;

    final byMonth = <int, List<MapMoment>>{};
    final sorted = [...moments]
      ..sort((a, b) => a.momentDate.compareTo(b.momentDate));
    for (final m in sorted) {
      byMonth
          .putIfAbsent(MomenAge.of(birth, m.momentDate).months, () => [])
          .add(MapMoment(m, media[m.id] ?? const []));
    }

    final b = MomenAge.day(birth);
    final day = MomenAge.day(today);
    final mapLetters = <int, List<MapLetter>>{};
    var sealedCount = 0;
    var openedCount = 0;
    for (final l in letters) {
      final env = l.letter;
      if (env == null) continue;
      final sealed = env.openOn.isAfter(day);
      sealed ? sealedCount++ : openedCount++;
      mapLetters
          .putIfAbsent(MomenAge.of(birth, env.openOn).months, () => [])
          .add(MapLetter(l.id, env.openOn, sealed: sealed));
    }
    return YearMap(
      y,
      maxYear,
      [
        for (var i = 0; i < stones; i++)
          MapStop(
            index: i,
            months: first + i,
            start: MomenAge.anniversary(b, first + i),
            end: MomenAge.anniversary(
              b,
              first + i + 1,
            ).subtract(const Duration(days: 1)),
            state: first + i < age
                ? StopState.past
                : first + i == age
                ? StopState.now
                : StopState.future,
            entries: byMonth[first + i] ?? const [],
            flags: [
              for (final e in events)
                if (e.month == first + i && !hiddenEvents.contains(e.key))
                  e.name,
            ],
            letters: mapLetters[first + i] ?? const [],
          ),
      ],
      sealedLetters: sealedCount,
      openedLetters: openedCount,
    );
  }
}
