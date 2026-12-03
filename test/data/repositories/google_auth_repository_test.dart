import 'dart:convert';

import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/data/api/google_auth_api.dart';
import 'package:arunika_app/data/models/request/signup_request.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each request with the next queued (status, body) and records it.
class _ScriptedAdapter implements HttpClientAdapter {
  final List<(int, Map<String, dynamic>)> replies;
  final List<RequestOptions> requests = [];

  _ScriptedAdapter(this.replies);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = replies.removeAt(0);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final now = DateTime(2026, 12, 3, 10);

  (GoogleAuthRepository, _ScriptedAdapter) build(
    List<(int, Map<String, dynamic>)> replies,
  ) {
    final adapter = _ScriptedAdapter(replies);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    return (
      GoogleAuthRepository(
        GoogleAuthApi(dio: dio, authenticatedDio: dio),
        now: () => now,
      ),
      adapter,
    );
  }

  test('a linked Google account returns a session', () async {
    final (repo, adapter) = build([
      (
        200,
        {
          'access_token': 'a',
          'refresh_token': 'r',
          'user_id': 'u1',
          'linked': true,
        },
      ),
    ]);

    final outcome = await repo.signIn('tok');

    expect(outcome, isA<GoogleSignedIn>());
    final session = (outcome as GoogleSignedIn).session;
    expect(session.userId, 'u1');
    expect(session.linked, isTrue);
    expect(adapter.requests.single.path, ApiPaths.googleSignIn);
    expect(adapter.requests.single.data, {'id_token': 'tok'});
  });

  test('a new Google user gets a sign-up ticket and prefill', () async {
    final (repo, _) = build([
      (
        200,
        {
          'needs_profile': true,
          'signup_ticket': 'ticket',
          'expires_in': 900,
          'prefill': {'name': 'Rahma', 'email': 'rahma@gmail.com'},
        },
      ),
    ]);

    final outcome = await repo.signIn('tok') as GoogleNeedsProfile;

    expect(outcome.signupTicket, 'ticket');
    expect(outcome.name, 'Rahma');
    expect(outcome.email, 'rahma@gmail.com');
    expect(outcome.expiresAt, now.add(const Duration(minutes: 15)));
  });

  test('an unproven email account asks for its password', () async {
    final (repo, _) = build([
      (
        409,
        {
          'code': 'NEEDS_PASSWORD_TO_LINK',
          'link_ticket': 'link',
          'email': 'b•••@gmail.com',
        },
      ),
    ]);

    final outcome = await repo.signIn('tok') as GoogleNeedsPassword;

    expect(outcome.linkTicket, 'link');
    expect(outcome.emailMasked, 'b•••@gmail.com');
  });

  test('a refusal surfaces its code', () async {
    final (repo, _) = build([
      (403, {'code': 'FEATURE_DISABLED', 'error': 'off'}),
    ]);

    expect(
      () => repo.signIn('tok'),
      throwsA(
        isA<AuthApiException>()
            .having((e) => e.code, 'code', 'FEATURE_DISABLED')
            .having((e) => e.status, 'status', 403),
      ),
    );
  });

  test('complete-signup sends the ticket, child and every consent', () async {
    final (repo, adapter) = build([
      (201, {'access_token': 'a', 'refresh_token': 'r', 'user_id': 'u1'}),
    ]);

    await repo.completeSignup(
      signupTicket: 'ticket',
      fullName: 'Rahma',
      child: ChildRequest(
        name: 'Hamiz',
        gender: 'Laki-Laki',
        dateOfBirth: '2022-01-01T00:00:00.000',
      ),
    );

    final body = adapter.requests.single.data as Map<String, dynamic>;
    expect(adapter.requests.single.path, ApiPaths.googleCompleteSignup);
    expect(body['signup_ticket'], 'ticket');
    expect(body['full_name'], 'Rahma');
    expect((body['child'] as Map)['name'], 'Hamiz');
    expect(
      (body['consent'] as Map).keys,
      containsAll(['terms_version', 'privacy_version', 'parental_version']),
    );
  });

  test('login methods parse, skipping unknown providers', () async {
    final (repo, _) = build([
      (
        200,
        {
          'data': [
            {
              'provider': 'password',
              'email': 'a@b.c',
              'linked_via': 'signup',
              'created_at': '2026-11-01T00:00:00Z',
              'last_used_at': null,
              'removable': true,
            },
            {'provider': 'apple', 'email': 'x', 'removable': true},
          ],
        },
      ),
    ]);

    final methods = await repo.loginMethods();

    expect(methods, hasLength(1));
    expect(methods.single.provider, LoginProvider.password);
    expect(methods.single.removable, isTrue);
  });

  test('unlink and password changes carry the re-auth token', () async {
    final (repo, adapter) = build([(204, {}), (204, {})]);

    await repo.unlink(LoginProvider.google, 'reauth');
    await repo.setPassword('rahasia123', reauthToken: 'reauth');

    expect(adapter.requests[0].method, 'DELETE');
    expect(adapter.requests[0].path, ApiPaths.loginMethod('google'));
    expect(adapter.requests[0].headers['X-Reauth-Token'], 'reauth');
    expect(adapter.requests[1].path, ApiPaths.userPassword);
    expect(adapter.requests[1].headers['X-Reauth-Token'], 'reauth');
    expect(adapter.requests[1].data, {'new_password': 'rahasia123'});
  });
}
