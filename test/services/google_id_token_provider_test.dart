import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

void main() {
  const canceled = GoogleSignInException(
    code: GoogleSignInExceptionCode.canceled,
    description: '[16] Account reauth failed.',
  );
  const interrupted = GoogleSignInException(
    code: GoogleSignInExceptionCode.interrupted,
  );
  const misconfigured = GoogleSignInException(
    code: GoogleSignInExceptionCode.clientConfigurationError,
    description: 'bad client',
  );

  group('googleSignInFailureFor', () {
    test('canceled and interrupted stay silent by default (R1.3)', () {
      expect(googleSignInFailureFor(canceled, diagnostics: false), isNull);
      expect(googleSignInFailureFor(interrupted, diagnostics: false), isNull);
    });

    test('diagnostics reports canceled with its code and description', () {
      expect(
        googleSignInFailureFor(canceled, diagnostics: true)?.message,
        'canceled: [16] Account reauth failed.',
      );
      expect(
        googleSignInFailureFor(interrupted, diagnostics: true)?.message,
        startsWith('interrupted'),
      );
    });

    test('other codes fail with or without diagnostics', () {
      expect(
        googleSignInFailureFor(misconfigured, diagnostics: false)?.message,
        'clientConfigurationError: bad client',
      );
    });
  });
}
