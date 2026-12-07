import 'package:arunika_app/core/parent_gate/parent_gate_api.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate_screen.dart';
import 'package:arunika_app/core/utils/parental_gate_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Header carrying the server parent-gate token on gated routes.
const parentGateHeader = 'X-Parent-Gate';

/// Request options for a gated route, merged with [headers].
Options gateOptions(String token, [Map<String, dynamic>? headers]) =>
    Options(headers: {...?headers, parentGateHeader: token});

/// True when a call was refused because the gate token is missing or old.
bool isParentGateRequired(Object error) {
  if (error is! DioException) return false;
  final data = error.response?.data;
  return error.response?.statusCode == 403 &&
      data is Map &&
      data['code'] == 'PARENT_GATE_REQUIRED';
}

/// Thrown when the parent closed the gate instead of answering.
class GateCancelled implements Exception {
  const GateCancelled();
}

/// The server-side parent gate (design D-GATE). The token lives in memory only
/// and is reused while more than a minute remains.
class ServerParentGate {
  static const margin = Duration(seconds: 60);

  final ParentGateApi api;
  final DateTime Function() clock;
  GateToken? _token;

  ServerParentGate(this.api, {this.clock = DateTime.now});

  /// The cached token while it is still usable.
  String? get cachedToken {
    final t = _token;
    if (t == null || t.expiresAt.difference(clock()) <= margin) return null;
    return t.token;
  }

  void remember(GateToken token) {
    _token = token;
    // Passing the server gate also passes the app's session gate; the
    // reverse is not true.
    ParentalGateSession.passed = true;
  }

  void invalidate() => _token = null;

  /// A usable token, asking the question when needed. Null when the parent
  /// leaves the gate.
  Future<String?> ensureToken(BuildContext context) async {
    final cached = cachedToken;
    if (cached != null) return cached;
    final token = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<GateToken>(
        settings: const RouteSettings(name: 'pp-gate'),
        builder: (_) => ServerParentGateScreen(api: api, clock: clock),
      ),
    );
    if (token == null) return null;
    remember(token);
    return token.token;
  }

  /// Runs a gated [call]; on 403 `PARENT_GATE_REQUIRED` the cached token is
  /// dropped and the parent is asked once more.
  Future<T> run<T>(
    Future<String?> Function() ask,
    Future<T> Function(String token) call,
  ) async {
    final token = await ask();
    if (token == null) throw const GateCancelled();
    try {
      return await call(token);
    } catch (e) {
      if (!_refused(e)) rethrow;
      invalidate();
      final again = await ask();
      if (again == null) throw const GateCancelled();
      return call(again);
    }
  }

  static bool _refused(Object e) =>
      isParentGateRequired(e) ||
      (e is GateRefusal && e.code == 'PARENT_GATE_REQUIRED');
}

/// Implemented by feature API errors so [ServerParentGate.run] can see a
/// refused token after they have mapped the Dio error.
abstract class GateRefusal {
  String get code;
}
