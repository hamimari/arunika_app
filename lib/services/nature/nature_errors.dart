import 'package:dio/dio.dart';

/// Why Tanya Alam said no. Each of these has its own screen, because they ask
/// the family for different things.
enum NatureBlock {
  /// No active Akses Premium: the child sees the locked preview.
  purchaseRequired,

  /// The terms have not been accepted, or their version changed.
  consentRequired,

  /// Today's photos are used up.
  quotaReached,

  /// Too many photos from this device across accounts, too fast.
  rateLimited,

  /// The backoffice switched the feature off.
  disabled,

  /// No answer came back.
  network,

  /// Anything else.
  unknown,
}

/// A refusal from the Tanya Alam API, mapped to something the app can show.
class NatureException implements Exception {
  final NatureBlock block;
  final int? status;

  const NatureException(this.block, {this.status});

  bool get isNetwork => block == NatureBlock.network;

  /// Maps the backend's codes. The status alone is not enough: 403 is both a
  /// missing consent and a device cap, and they lead to different screens.
  factory NatureException.fromDio(DioException error) {
    final response = error.response;
    if (response == null) return const NatureException(NatureBlock.network);
    final data = response.data;
    final code = data is Map<String, dynamic> ? data['code'] as String? : null;
    switch (code) {
      case 'PURCHASE_REQUIRED':
        return NatureException(
          NatureBlock.purchaseRequired,
          status: response.statusCode,
        );
      case 'CONSENT_REQUIRED':
        return NatureException(
          NatureBlock.consentRequired,
          status: response.statusCode,
        );
      case 'DAILY_LIMIT':
        return NatureException(
          NatureBlock.quotaReached,
          status: response.statusCode,
        );
      case 'RATE_LIMITED':
        return NatureException(
          NatureBlock.rateLimited,
          status: response.statusCode,
        );
      case 'PAUSED':
        return NatureException(
          NatureBlock.disabled,
          status: response.statusCode,
        );
      default:
        return NatureException(
          NatureBlock.unknown,
          status: response.statusCode,
        );
    }
  }

  @override
  String toString() => 'NatureException($block, status: $status)';
}
