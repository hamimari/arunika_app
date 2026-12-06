import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_merge.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final birth = DateTime(2026, 1, 31);

  group('MomenAge', () {
    test('months, weeks and days', () {
      final a = MomenAge.of(DateTime(2026, 1, 1), DateTime(2026, 5, 23));
      expect((a.months, a.weeks, a.days), (4, 3, 1));
      expect(a.shortLabel, '4 bln 3 mgg');
    });

    test('before or on the birth date is zero', () {
      expect(MomenAge.of(birth, birth).totalDays, 0);
      expect(MomenAge.of(birth, DateTime(2025, 12, 1)).months, 0);
    });

    test('a 31st birth clamps to the end of shorter months', () {
      expect(MomenAge.anniversary(birth, 1), DateTime(2026, 2, 28));
      expect(MomenAge.anniversary(birth, 2), DateTime(2026, 3, 31));
    });

    test('groups switch to years at 24 months', () {
      expect(MomenAge.of(birth, DateTime(2026, 6, 30)).groupKey, 'b6');
      expect(MomenAge.of(birth, DateTime(2028, 2, 1)).groupKey, 't3');
      expect(MomenAge.groupTitle('b6'), 'Bulan ke-6');
      expect(MomenAge.groupTitle('t3'), 'Tahun ke-3');
    });

    test('month-day window lasts seven days', () {
      final b = DateTime(2026, 1, 10);
      expect(MomenAge.monthDayWindow(b, DateTime(2026, 3, 10)), 2);
      expect(MomenAge.monthDayWindow(b, DateTime(2026, 3, 16)), 2);
      expect(MomenAge.monthDayWindow(b, DateTime(2026, 3, 17)), isNull);
    });
  });

  group('mergeMoments', () {
    MomentBody body(String title, String note, String at) => MomentBody(
      title: title,
      note: note,
      tag: MomentTag.bebas,
      momentDate: DateTime(2026, 3, 1),
      authorLabel: AuthorLabel.bunda,
      fieldUpdatedAt: {'title': at, 'note': at},
    );

    test('newer field wins per field', () {
      final local = body('Lokal', 'lama', '2026-03-01T10:00:00Z')
        ..setField('title', 'Lokal baru', at: DateTime.utc(2026, 3, 2));
      final server = body('Server', 'server baru', '2026-03-01T12:00:00Z');
      final out = mergeMoments(local, server, otherAuthor: AuthorLabel.ayah);
      expect(out.title, 'Lokal baru');
      expect(out.note, 'server baru');
    });

    test('a tie goes to the server copy', () {
      final out = mergeMoments(
        body('Lokal', 'a', '2026-03-01T10:00:00Z'),
        body('Server', 'b', '2026-03-01T10:00:00Z'),
        otherAuthor: AuthorLabel.ayah,
      );
      expect(out.title, 'Server');
    });
  });
}
