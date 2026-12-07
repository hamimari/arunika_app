import 'package:arunika_app/constants/api_paths.dart';
import 'package:arunika_app/network/dio_client.dart';
import 'package:dio/dio.dart';

class GateChallenge {
  final String id;

  /// The server's question, e.g. "14 × 6".
  final String question;

  const GateChallenge(this.id, this.question);
}

class GateToken {
  final String token;
  final DateTime expiresAt;

  const GateToken(this.token, this.expiresAt);
}

/// A refused gate call. [code] is the backend's (`GATE_WRONG`,
/// `GATE_CHALLENGE_EXPIRED`, `GATE_LOCKED`, `GATE_UNAVAILABLE`,
/// `RATE_LIMITED`) or `OFFLINE`.
class GateError implements Exception {
  final String code;
  final int? retryAfterSeconds;
  final int? attemptsLeft;

  const GateError(this.code, {this.retryAfterSeconds, this.attemptsLeft});

  factory GateError.from(DioException e) {
    final data = e.response?.data;
    if (data is! Map) return const GateError('OFFLINE');
    return GateError(
      data['code'] as String? ?? 'UNKNOWN',
      retryAfterSeconds: (data['retry_after_s'] as num?)?.toInt(),
      attemptsLeft: (data['attempts_left'] as num?)?.toInt(),
    );
  }

  @override
  String toString() => 'GateError($code)';
}

class ParentGateApi {
  final Dio? _dio;

  ParentGateApi({Dio? dio}) : _dio = dio;

  Dio get _client => _dio ?? DioClient.dio;

  Future<GateChallenge> challenge() async {
    try {
      final res = await _client.post(
        ApiPaths.parentGateChallenge,
        data: <String, dynamic>{},
      );
      final data = res.data['data'] as Map;
      return GateChallenge(
        data['challenge_id'] as String,
        data['question'] as String,
      );
    } on DioException catch (e) {
      throw GateError.from(e);
    }
  }

  Future<GateToken> verify(String challengeId, int answer) async {
    try {
      final res = await _client.post(
        ApiPaths.parentGateVerify,
        data: {'challenge_id': challengeId, 'answer': answer},
      );
      final data = res.data['data'] as Map;
      return GateToken(
        data['gate_token'] as String,
        DateTime.parse(data['expires_at'] as String),
      );
    } on DioException catch (e) {
      throw GateError.from(e);
    }
  }
}
