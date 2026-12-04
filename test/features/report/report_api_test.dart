import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/data/api/notification_api.dart';
import 'package:arunika_app/features/report/data/report_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calls the report, play-event and notification endpoints', () async {
    final calls = <String>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, handler) {
            final week = o.queryParameters['week'];
            calls.add(
              '${o.method} ${o.path}${week == null ? '' : '?week=$week'}',
            );
            handler.resolve(
              Response(
                requestOptions: o,
                statusCode: 200,
                data: {
                  'data': {'weekly_summary': false},
                },
              ),
            );
          },
        ),
      );
    final api = ReportApi(dio: dio);

    await api.weekly('c1', week: '2026-W46');
    await api.huruf('c1');
    await api.angka('c1');
    await api.postPlayEvents('c1', []);
    expect(await api.weeklySummary(), isFalse);
    await api.setWeeklySummary(true);
    await NotificationApi(dio: dio).markRead('n1');

    expect(calls, [
      'GET /children/c1/report?week=2026-W46',
      'GET /children/c1/report/huruf',
      'GET /children/c1/report/angka',
      'POST /children/c1/play-events',
      'GET /notifications/preferences',
      'PATCH /notifications/preferences',
      'PATCH /notifications/n1/read',
    ]);
  });

  test('templated report copy', () {
    expect(AppStrings.reportStrongLetters(7), '7 dari 26 huruf lancar');
    expect(
      AppStrings.reportMinutesSince('3 Nov'),
      'Waktu main mulai dihitung 3 Nov.',
    );
    expect(AppStrings.reportUpdated('12.00'), 'Diperbarui 12.00');
    expect(AppStrings.reportHurufTitle('hamiz'), 'Laporan huruf hamiz');
  });
}
