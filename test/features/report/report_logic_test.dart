import 'package:arunika_app/features/report/data/play_event_queue.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/report/ui/report_copy.dart';
import 'package:arunika_app/services/push_link.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_report.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('free JSON without Premium keys parses with nulls', () {
    final huruf = HurufReport.fromJson({
      'from': '2026-11-16',
      'to': '2026-11-22',
      'premium': false,
      'totals': {'found': 9},
    });
    expect(huruf.found, 9);
    expect(huruf.mastery, isNull);
    expect(huruf.goals, isNull);
    expect(AngkaWeekReport.fromJson({'header': {}}).perCount, isNull);
  });

  test('week labels', () {
    final now = DateTime(2026, 11, 20);
    LearningReport r(String from, String to, {bool current = false}) =>
        LearningReport.fromJson(
          reportJson(from: from, to: to, current: current),
        );
    expect(
      weekTitle(r('2026-11-16', '2026-11-22', current: true), now),
      'Minggu ini · 16–22 Nov',
    );
    expect(
      weekTitle(r('2026-11-09', '2026-11-15'), now),
      'Minggu lalu · 9–15 Nov',
    );
    expect(weekTitle(r('2026-10-26', '2026-11-01'), now), '26 Okt – 1 Nov');
    expect(
      weekRange(DateTime(2025, 12, 29), DateTime(2026, 1, 4)),
      '29 Des – 4 Jan',
    );
    expect(isoWeek(DateTime.utc(2026, 11, 20, 5)), '2026-W47');
  });

  test('minutes, devices, letters and goals read as designed', () {
    expect(minutesLabel(42, 34), 'waktu main · +8');
    expect(minutesLabel(29, 34), 'waktu main · −5');
    expect(minutesLabel(34, 34), 'waktu main · sama');
    expect(minutesLabel(34, null), 'waktu main');
    const devices = [
      DeviceMinutes('me', 'phone', 26),
      DeviceMinutes('b', 'phone', 10),
      DeviceMinutes('c', 'phone', 6),
    ];
    expect(deviceLabels(devices, 'me'), ['HP ini', 'HP', 'HP 2']);
    expect(
      deviceSentence(devices.sublist(0, 2), 'me'),
      'Dimainkan di HP ini (26 mnt) dan HP (10 mnt).',
    );
    expect(
      letterDetail(
        const LetterMastery(
          letter: 'B',
          state: ReportState.strong,
          found: 3,
          built: 2,
          words: ['bantal', 'bola', 'buku'],
          confusions: {'D': 1},
        ),
      ),
      'Huruf B: lancar. 3 benda ditemukan (bantal, bola, buku). 2 kata '
      'disusun sendiri. Pernah tertukar dengan D satu kali.',
    );
    expect(
      letterDetail(const LetterMastery(letter: 'C', attempts: 2)),
      'Huruf C: belum. Mencoba 2 kali, belum menemukan benda.',
    );
    expect(
      goalText(const ReportGoal('suku_kata', 'progress', 40, 2)),
      'Memecah kata menjadi suku kata (level 2, 40%)',
    );
    expect(
      goalText(const ReportGoal('susun_huruf', 'not_started', 0, 3)),
      'Menyusun huruf menjadi kata (level 3, belum mulai)',
    );
  });

  group('play time', () {
    late DateTime now;
    var on = true;
    late PlayEventQueue queue;
    late PlayTimeTracker tracker;

    setUp(() {
      now = DateTime(2026, 11, 20, 9);
      on = true;
      queue = PlayEventQueue();
      tracker = PlayTimeTracker(
        queue: queue,
        enabled: () => on,
        childId: () async => 'c1',
        send: (_, __) async {},
        now: () => now,
      );
    });

    void wait(int s) => now = now.add(Duration(seconds: s));

    Future<List<String>> events() async {
      await tracker.saved;
      return [
        for (final r in await queue.all())
          '${r['event']['feature']}:${r['event']['duration_s']}',
      ];
    }

    test('times the innermost feature and pauses in the background', () async {
      tracker.enter('huruf');
      wait(10);
      tracker.enter('berburu_huruf');
      wait(20);
      tracker.exit('berburu_huruf');
      wait(7);
      tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
      wait(100);
      tracker.exit('huruf');
      expect(await events(), ['huruf:10', 'berburu_huruf:20', 'huruf:7']);
    });

    test('drops short visits and splits long ones', () async {
      tracker.enter('angka');
      wait(4);
      tracker.exit('angka');
      tracker.enter('angka');
      wait(7300);
      tracker.exit('angka');
      expect(await events(), ['angka:3600', 'angka:3600', 'angka:100']);
    });

    test('records nothing while the flag is off', () async {
      on = false;
      tracker.enter('angka');
      wait(60);
      tracker.exit('angka');
      expect(await events(), isEmpty);
    });

    test('flush keeps events offline and clears what was answered', () async {
      await queue.add('c1', {'id': 'a'});
      await queue.add('c1', {'id': 'b'});
      await queue.flush(
        (_, __) async =>
            throw DioException(requestOptions: RequestOptions(path: '/')),
      );
      expect(await queue.all(), hasLength(2));
      await queue.flush((_, __) async {});
      expect(await queue.all(), isEmpty);
    });
  });

  test('a report push carries its week and notification', () {
    final link = PushLink.fromData({
      'link_type': 'report',
      'link_id': 'c1',
      'week': '2026-W47',
      'notification_id': 'n1',
    });
    expect(link.type, PushLinkType.report);
    expect(link.week, '2026-W47');
    expect(link.notificationId, 'n1');
  });
}
