import 'package:arunika_app/core/parent_gate/parent_gate_api.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/core/utils/parental_gate_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/peta_petualangan/fakes.dart';

/// Answers from a script; a [GateError] entry is thrown.
class ScriptedGateApi extends ParentGateApi {
  final challenges = <Object>[];
  final verifications = <Object>[];
  final answers = <int>[];
  var asked = 0;

  @override
  Future<GateChallenge> challenge() async {
    asked++;
    final next = challenges.isEmpty
        ? const GateChallenge('c1', '14 × 6')
        : challenges.removeAt(0);
    if (next is GateError) throw next;
    return next as GateChallenge;
  }

  @override
  Future<GateToken> verify(String challengeId, int answer) async {
    answers.add(answer);
    final next = verifications.removeAt(0);
    if (next is GateError) throw next;
    return next as GateToken;
  }
}

void main() {
  var now = DateTime(2026, 12, 8, 10);
  GateToken token(String name) =>
      GateToken(name, now.add(const Duration(minutes: 10)));

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    now = DateTime(2026, 12, 8, 10);
    ParentalGateSession.passed = false;
  });

  group('token', () {
    test('is reused while more than a minute remains, then expires', () {
      final gate = ServerParentGate(ScriptedGateApi(), clock: () => now);
      expect(gate.cachedToken, isNull);
      gate.remember(token('t1'));
      expect(ParentalGateSession.passed, isTrue);
      now = now.add(const Duration(minutes: 8, seconds: 59));
      expect(gate.cachedToken, 't1');
      now = now.add(const Duration(seconds: 1));
      expect(gate.cachedToken, isNull);
    });

    test('is forgotten on invalidate', () {
      final gate = ServerParentGate(ScriptedGateApi(), clock: () => now)
        ..remember(token('t1'));
      gate.invalidate();
      expect(gate.cachedToken, isNull);
    });
  });

  group('retry once on 403', () {
    test('asks again and repeats the call with the new token', () async {
      final server = FakeServer(
        (call) => call.headers[parentGateHeader] == 'old'
            ? Reply.error(403, 'PARENT_GATE_REQUIRED')
            : const Reply(204),
      );
      final gate = ServerParentGate(ScriptedGateApi(), clock: () => now)
        ..remember(token('old'));
      var asked = 0;
      await gate.run(
        () async => ++asked == 1 ? gate.cachedToken : 'new',
        (t) => server.api().deleteMap(mapId, t),
      );
      expect(asked, 2);
      expect(
        [for (final c in server.calls) c.headers[parentGateHeader]],
        ['old', 'new'],
      );
      expect(gate.cachedToken, isNull, reason: 'the refused token is dropped');
    });

    test('a second refusal is passed on, not retried again', () async {
      final server = FakeServer(
        (_) => Reply.error(403, 'PARENT_GATE_REQUIRED'),
      );
      final gate = openGate();
      await expectLater(
        gate.run(
          () async => 'x',
          (t) => server.api().deleteMap(mapId, t),
        ),
        throwsA(anything),
      );
      expect(server.calls, hasLength(2));
    });

    test('also reads a raw Dio refusal', () async {
      final server = FakeServer(
        (_) => Reply.error(403, 'PARENT_GATE_REQUIRED'),
      );
      var calls = 0;
      await expectLater(
        openGate().run(() async => 'x', (t) {
          calls++;
          return server.dio().get<void>('/x', options: gateOptions(t));
        }),
        throwsA(anything),
      );
      expect(calls, 2);
    });

    test('other errors are not retried', () async {
      final server = FakeServer((_) => Reply.error(404, 'MAP_NOT_FOUND'));
      await expectLater(
        openGate().run(
          () async => 'x',
          (t) => server.api().deleteMap(mapId, t),
        ),
        throwsA(anything),
      );
      expect(server.calls, hasLength(1));
    });

    test('leaving the gate cancels the call', () async {
      var called = false;
      await expectLater(
        openGate().run(() async => null, (t) async => called = true),
        throwsA(isA<GateCancelled>()),
      );
      expect(called, isFalse);
    });
  });

  group('screen', () {
    late ScriptedGateApi api;
    late ServerParentGate gate;
    String? result;
    var finished = false;

    Future<void> open(WidgetTester tester) async {
      finished = false;
      result = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await gate.ensureToken(context);
                finished = true;
              },
              child: const Text('buka'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('buka'));
      await tester.pumpAndSettle();
    }

    Future<void> answer(WidgetTester tester, String value) async {
      await tester.enterText(find.byKey(const ValueKey('gate-answer')), value);
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
    }

    setUp(() {
      api = ScriptedGateApi();
      gate = ServerParentGate(api, clock: () => now);
    });

    testWidgets('shows the server question and returns the token', (
      tester,
    ) async {
      api.verifications.add(token('fresh'));
      await open(tester);
      expect(find.text('14 × 6  =  ?'), findsOneWidget);
      await answer(tester, '84');
      expect((finished, result), (true, 'fresh'));
      expect(api.answers, [84]);

      // The next gated action does not ask again.
      await tester.tap(find.text('buka'));
      await tester.pumpAndSettle();
      expect(api.asked, 1);
    });

    testWidgets('a wrong answer is kind, and a spent question is replaced', (
      tester,
    ) async {
      api.verifications.addAll([
        const GateError('GATE_WRONG', attemptsLeft: 1),
        const GateError('GATE_WRONG', attemptsLeft: 0),
      ]);
      api.challenges.addAll([
        const GateChallenge('c1', '14 × 6'),
        const GateChallenge('c2', '12 × 7'),
      ]);
      await open(tester);
      await answer(tester, '1');
      expect(find.text('Jawaban kurang tepat. Coba lagi.'), findsOneWidget);
      expect(find.textContaining('salah'), findsNothing);
      expect(api.asked, 1);
      await answer(tester, '2');
      expect(find.text('12 × 7  =  ?'), findsOneWidget);
    });

    testWidgets('locked message gives the minutes to wait', (tester) async {
      api.verifications.add(
        const GateError('GATE_LOCKED', retryAfterSeconds: 840),
      );
      await open(tester);
      await answer(tester, '1');
      expect(find.text('Coba lagi dalam 14 menit'), findsOneWidget);
      expect(find.byKey(const ValueKey('gate-answer')), findsNothing);
    });

    testWidgets('offline offers to try again, and leaving gives no token', (
      tester,
    ) async {
      api.challenges.add(const GateError('OFFLINE'));
      await open(tester);
      expect(find.byKey(const ValueKey('gate-blocked')), findsOneWidget);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('14 × 6  =  ?'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect((finished, result), (true, null));
      expect(ParentalGateSession.passed, isFalse);
    });
  });

  group('api', () {
    test('reads the challenge and the token', () async {
      final server = FakeServer(
        (call) => call.path.endsWith('challenge')
            ? Reply.data({'challenge_id': 'c9', 'question': '3 × 4'}, 201)
            : Reply.data({
                'gate_token': 'jwt',
                'expires_at': '2026-12-08T10:10:00Z',
              }),
      );
      final api = ParentGateApi(dio: server.dio());
      expect((await api.challenge()).question, '3 × 4');
      expect((await api.verify('c9', 12)).token, 'jwt');
      expect(server.calls.last.json, {'challenge_id': 'c9', 'answer': 12});
    });

    test('maps refusals and no network', () async {
      final server = FakeServer(
        (_) => Reply.error(429, 'GATE_LOCKED', {'retry_after_s': 60}),
      );
      final api = ParentGateApi(dio: server.dio());
      await expectLater(
        api.challenge(),
        throwsA(
          isA<GateError>()
              .having((e) => e.code, 'code', 'GATE_LOCKED')
              .having((e) => e.retryAfterSeconds, 'retry', 60),
        ),
      );
      server.offline = true;
      await expectLater(
        api.verify('c', 1),
        throwsA(isA<GateError>().having((e) => e.code, 'code', 'OFFLINE')),
      );
    });
  });
}
