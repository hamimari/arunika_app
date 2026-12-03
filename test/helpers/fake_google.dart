import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';

/// Google account picker stand-in: returns [token] (null = cancelled), or
/// throws [error].
class FakeGoogleIdTokenProvider implements GoogleIdTokenProvider {
  String? token;
  Object? error;
  bool configured;
  int signIns = 0;
  int signOuts = 0;

  FakeGoogleIdTokenProvider({
    this.token = 'google-id-token',
    this.error,
    this.configured = true,
  });

  @override
  bool get isConfigured => configured;

  @override
  Future<String?> signIn() async {
    signIns++;
    if (error != null) throw error!;
    return token;
  }

  @override
  Future<void> signOut() async => signOuts++;
}

class _StaticFlagsApi extends FeatureFlagApi {
  final Map<String, dynamic> flags;
  _StaticFlagsApi(this.flags);

  @override
  Future<Map<String, dynamic>> fetchFlags() async => flags;
}

/// Registers feature flags and a fake Google provider for screens that show
/// "Masuk dengan Google". Google is hidden unless [googleLogin] is true.
Future<FakeGoogleIdTokenProvider> registerGoogleTestDeps({
  bool googleLogin = false,
  FakeGoogleIdTokenProvider? google,
}) async {
  unregisterGoogleTestDeps();
  final flags = FeatureFlagsNotifier(
    _StaticFlagsApi({FeatureFlag.googleLogin: googleLogin}),
  );
  await flags.refresh();
  locator.registerSingleton<FeatureFlagsNotifier>(flags);
  final provider = google ?? FakeGoogleIdTokenProvider();
  locator.registerSingleton<GoogleIdTokenProvider>(provider);
  return provider;
}

void unregisterGoogleTestDeps() {
  if (locator.isRegistered<FeatureFlagsNotifier>()) {
    locator.unregister<FeatureFlagsNotifier>();
  }
  if (locator.isRegistered<GoogleIdTokenProvider>()) {
    locator.unregister<GoogleIdTokenProvider>();
  }
}
