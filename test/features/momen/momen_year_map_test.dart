import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_defaults.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:flutter_test/flutter_test.dart';

Moment m(
  String id,
  DateTime date, {
  MomentTag tag = MomentTag.bebas,
  bool locked = false,
}) => Moment(
  id: id,
  childId: 'c1',
  tag: tag,
  source: 'manual',
  momentDate: date,
  body: MomentBody(
    title: id,
    tag: tag,
    momentDate: date,
    authorLabel: AuthorLabel.bunda,
    locked: locked,
  ),
  updatedAt: DateTime.utc(2026, 1, 1),
);

List<MomentMedia> photo(String id) => [
  MomentMedia(momentId: id, n: 0, kind: 'photo', thumbPath: '/t/$id.jpg'),
];

Moment letter(String id, DateTime openOn) => Moment(
  id: id,
  childId: 'c1',
  kind: 'letter',
  momentDate: DateTime(2026, 2, 1),
  letter: LetterEnvelope(
    title: 'Rahasia',
    authorLabel: AuthorLabel.bunda,
    writtenAt: DateTime(2026, 2, 1),
    openRule: 'date',
    openOn: openOn,
    sealed: 'x',
  ),
  updatedAt: DateTime.utc(2026, 1, 1),
);

const events = [
  MomenEventDef('aqiqah', 'Aqiqah', '', '', null, month: 0),
  MomenEventDef('tedhak_siten', 'Tedhak siten', '', '', null, month: 7),
  MomenEventDef('ultah_1', 'Ulang tahun ke-1', '', '', null, month: 12),
  MomenEventDef('lain', 'Acara lain', '', '', null),
];

void main() {
  final birth = DateTime(2026, 1, 15);

  YearMap build(
    DateTime today, {
    int? year,
    List<Moment> moments = const [],
    Map<String, List<MomentMedia>> media = const {},
    Set<String> hidden = const {},
    List<Moment> letters = const [],
    DateTime? born,
  }) => YearMap.build(
    birth: born ?? birth,
    today: today,
    year: year,
    moments: moments,
    letters: letters,
    media: media,
    events: events,
    hiddenEvents: hidden,
  );

  test('a 5 month old has past, current and future stones', () {
    final map = build(DateTime(2026, 6, 20));
    expect(map.year, 1);
    expect(map.maxYear, 1);
    expect(map.stops, hasLength(12));
    expect(map.stops.map((s) => s.state).toList(), [
      ...List.filled(5, StopState.past),
      StopState.now,
      ...List.filled(6, StopState.future),
    ]);
    expect(map.current?.months, 5);
    expect(map.stops[5].start, DateTime(2026, 6, 15));
    expect(map.stops[5].end, DateTime(2026, 7, 14));
  });

  test('the next year starts on the birthday and past years are all past', () {
    final map = build(DateTime(2027, 1, 15));
    expect((map.year, map.maxYear), (2, 2));
    expect(map.current?.index, 0);
    expect(map.stops[0].months, 12);
    final first = build(DateTime(2027, 1, 15), year: 1);
    expect(first.stops.every((s) => s.state == StopState.past), isTrue);
    expect(first.current, isNull);
  });

  test('a child born on 29 February has a birthday on 28 February', () {
    final map = build(DateTime(2029, 2, 28), born: DateTime(2028, 2, 29));
    expect(map.year, 2);
    expect(map.stops[0].start, DateTime(2029, 2, 28));
  });

  test('a month with no, one and ten moments', () {
    final ten = [
      for (var i = 0; i < 10; i++) m('t$i', DateTime(2026, 3, 16 + i)),
    ];
    final map = build(
      DateTime(2026, 6, 20),
      moments: [...ten, m('one', DateTime(2026, 2, 20))],
    );
    expect(map.stops[0].entries, isEmpty);
    expect(map.stops[1].entries.map((e) => e.moment.id), ['one']);
    expect(map.stops[2].entries, hasLength(10));
  });

  test('the cover is the monthly photo, else the earliest unlocked photo', () {
    final moments = [
      m('late', DateTime(2026, 3, 30)),
      m('early', DateTime(2026, 3, 18)),
      m('secret', DateTime(2026, 3, 16), locked: true),
    ];
    final media = {for (final x in moments) x.id: photo(x.id)};
    expect(
      build(
        DateTime(2026, 6, 20),
        moments: moments,
        media: media,
      ).stops[2].cover?.moment.id,
      'early',
    );
    final monthly = m('monthly', DateTime(2026, 3, 29), tag: MomentTag.bulanan);
    final map = build(
      DateTime(2026, 6, 20),
      moments: [...moments, monthly],
      media: {...media, 'monthly': photo('monthly')},
    );
    expect(map.stops[2].cover?.moment.id, 'monthly');
  });

  test('a month with only locked moments has no photo to show', () {
    final map = build(
      DateTime(2026, 6, 20),
      moments: [m('secret', DateTime(2026, 3, 16), locked: true)],
      media: {'secret': photo('secret')},
    );
    expect(map.stops[2].onlyLocked, isTrue);
    expect(map.stops[2].cover?.photo, isNull);
  });

  test('flags sit on their month unless the family hid the event', () {
    final map = build(DateTime(2026, 6, 20));
    expect(map.stops[0].flags, ['Aqiqah']);
    expect(map.stops[7].flags, ['Tedhak siten']);
    expect(map.stops.expand((s) => s.flags), hasLength(2));
    expect(
      build(DateTime(2026, 6, 20), hidden: {'tedhak_siten'}).stops[7].flags,
      isEmpty,
    );
    expect(build(DateTime(2027, 3, 1)).stops[0].flags, ['Ulang tahun ke-1']);
  });

  test('map themes come from the content, with the defaults as fallback', () {
    final bundled = MomenContent.fromJson(momenDefaultContent);
    expect(
      bundled.mapTheme(1).sceneryUrl,
      'https://media.haloarunika.com/momen/map/year-1/scenery.svg',
    );
    expect(bundled.mapThemes.map((t) => t.name), [
      'Kebun',
      'Pantai',
      'Hutan',
      'Sawah',
      'Gunung',
      'Kota kecil',
      'Laut',
      'Langit malam',
    ]);
    expect(bundled.mapTheme(5).year, 5);
    expect(bundled.mapTheme(8).labelY, 218);
    expect(
      bundled.mapTheme(12).year,
      8,
      reason: 'past year 8 the last landscape stands in',
    );
    expect(bundled.events.firstWhere((e) => e.key == 'tedhak_siten').month, 7);
    final old = MomenContent.fromJson(const {'events': [], 'themes': []});
    expect(old.mapTheme(1).year, 1);
  });

  group('letters', () {
    test(
      'a sealed letter sits on the month it opens and counts for the post box',
      () {
        final map = build(
          DateTime(2026, 6, 20),
          letters: [
            letter('l1', DateTime(2026, 9, 15)),
            letter('l2', DateTime(2027, 1, 15)),
          ],
        );
        expect(map.sealedLetters, 2);
        expect(map.openedLetters, 0);
        expect(map.stops[8].letters.single.sealed, isTrue);
        expect(map.stops[8].letters.single.openOn, DateTime(2026, 9, 15));
        // The second one opens on the first birthday: next year's map.
        expect(map.stops.expand((s) => s.letters).length, 1);
      },
    );

    test('an opened letter is a faded envelope on the month it opened', () {
      final map = build(
        DateTime(2026, 6, 20),
        letters: [letter('l1', DateTime(2026, 4, 15))],
      );
      expect(map.sealedLetters, 0);
      expect(map.openedLetters, 1);
      expect(map.stops[3].letters.single.sealed, isFalse);
    });

    test('a letter opening today is already open', () {
      final map = build(
        DateTime(2026, 6, 15),
        letters: [letter('l1', DateTime(2026, 6, 15))],
      );
      expect(map.sealedLetters, 0);
      expect(map.stops[5].letters.single.sealed, isFalse);
    });
  });

  test('a moment with no photo still pins its month', () {
    final map = build(
      DateTime(2026, 6, 20),
      moments: [m('Timbang', DateTime(2026, 5, 20), tag: MomentTag.ukur)],
    );
    final stop = map.stops[4];
    expect(stop.entries, hasLength(1));
    expect(stop.cover?.photo, isNull);
    expect(stop.cover?.locked, isFalse);
  });

  test('the map stops after year 8', () {
    expect(
      YearMap.beyondMaps(DateTime(2026, 1, 15), DateTime(2034, 1, 14)),
      isFalse,
    );
    expect(
      YearMap.beyondMaps(DateTime(2026, 1, 15), DateTime(2034, 1, 15)),
      isTrue,
    );
  });
}
