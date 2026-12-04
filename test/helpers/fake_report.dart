import 'package:arunika_app/features/report/data/report_api.dart';
import 'package:dio/dio.dart';

Map<String, dynamic> reportJson({
  String from = '2026-11-16',
  String to = '2026-11-22',
  String week = '2026-W47',
  bool current = true,
  bool premium = false,
  bool played = true,
}) => {
  'child': {'id': 'c1', 'name': 'hamiz'},
  'week': week,
  'from': from,
  'to': to,
  'is_current': current,
  'prev_week': '2026-W46',
  'next_week': current ? null : '2026-W47',
  'generated_at': '2026-11-20T05:00:00Z',
  'premium': premium,
  'weekly': {
    'minutes': played ? 42 : 0,
    'active_days': played ? 5 : 0,
    'found': played ? 9 : 0,
    'devices': [
      if (played) {'id': 'd1', 'kind': 'tablet', 'minutes': 42},
    ],
    'favourite': played ? 'berburu_huruf' : null,
    'has_activity': played,
  },
  'features': [
    if (played)
      {
        'feature': 'huruf',
        'played_this_week': true,
        'strong_letters': 7,
        'total_letters': 26,
        'tip': premium ? 'Tip huruf.' : null,
        'tip_locked': !premium,
      },
    if (played)
      {
        'feature': 'angka',
        'played_this_week': false,
        'range': {'min': 1, 'max': 10},
        'levels_done': 2,
        'levels_total': 4,
        'tip': premium ? 'Tip angka.' : null,
        'tip_locked': !premium,
      },
  ],
};

class FakeReportApi extends ReportApi {
  bool offline = false;
  bool failSave = false;
  bool premium = false;
  bool played = true;
  final List<String?> weeks = [];
  final List<bool> saved = [];

  void _check() {
    if (offline) throw DioException(requestOptions: RequestOptions(path: '/'));
  }

  @override
  Future<Map<String, dynamic>> weekly(String childId, {String? week}) async {
    _check();
    weeks.add(week);
    return reportJson(
      week: week ?? '2026-W47',
      current: week == null,
      premium: premium,
      played: played,
    );
  }

  @override
  Future<bool> weeklySummary() async => true;

  @override
  Future<void> setWeeklySummary(bool on) async {
    if (failSave) _check();
    if (failSave) {
      throw DioException(requestOptions: RequestOptions(path: '/'));
    }
    saved.add(on);
  }
}
