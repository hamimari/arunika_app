import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/data/repositories/premium_pack_repository.dart';
import 'package:arunika_app/data/repositories/profile_loader.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/data/report_api.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/services/billing_service.dart';
import 'package:arunika_app/core/auth/session_starter.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/hub_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/hunt_editor_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/join_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/map_editor_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/play_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/bloc/share_cubit.dart';
import 'package:arunika_app/features/peta_petualangan/data/hunt_repository.dart';
import 'package:arunika_app/features/peta_petualangan/data/map_sync.dart';
import 'package:arunika_app/features/peta_petualangan/data/pack_cache.dart';
import 'package:arunika_app/features/peta_petualangan/data/play_queue.dart';
import 'package:arunika_app/features/peta_petualangan/data/share_store.dart';
import 'package:arunika_app/features/peta_petualangan/data/trophy_sink.dart';
import 'package:arunika_app/features/peta_petualangan/pp_di.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Everything is registered lazily, so wiring the container touches no
/// platform code — this proves the graph resolves, catching a registration
/// that is missing or depends on something that isn't registered.
void main() {
  setUp(() async => locator.reset());
  tearDown(() async => locator.reset());

  test('wires the purchase and profile dependencies', () {
    setupLocator();

    final profiles = locator<ProfileLoader>();
    expect(profiles, isA<ProfileLoader>());
    expect(
      identical(profiles, locator<ProfileLoader>()),
      isTrue,
      reason: 'a lazy singleton, shared by every screen',
    );
    expect(locator<UserRepository>(), isA<UserRepository>());
    expect(locator<BhRepository>(), isA<BhRepository>());
    expect(locator<AuthNotifier>(), isA<AuthNotifier>());
    expect(locator<PremiumPackRepository>(), isA<PremiumPackRepository>());
    expect(locator.isRegistered<BillingService>(), isTrue);
  });

  test('wires Laporan Orang Tua', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();

    final repository = locator<ReportRepository>();
    expect(repository.tracker, same(locator<PlayTimeTracker>()));
    expect(repository.api, same(locator<ReportApi>()));
  });

  test('wires Masuk dengan Google', () {
    setupLocator();

    expect(
      locator<GoogleIdTokenProvider>(),
      isA<PluginGoogleIdTokenProvider>(),
    );
    expect(locator<GoogleAuthRepository>(), isA<GoogleAuthRepository>());
    expect(locator<SessionStarter>(), isA<SessionStarter>());
    final a = locator<GoogleSignInCubit>();
    final b = locator<GoogleSignInCubit>();
    expect(identical(a, b), isFalse, reason: 'one cubit per screen');
    a.close();
    b.close();
  });

  test('wires Peta Petualangan', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();

    expect(locator<MapSync>(), same(locator<MapSync>()));
    expect(locator<HuntRepository>(), isA<HuntRepository>());
    expect(locator<ShareStore>(), isA<ShareStore>());
    expect(locator<PackCache>(), isA<PackCache>());
    expect(locator<PlayQueue>(), isA<PlayQueue>());
    expect(locator<TrophySink>(), isA<LocalTrophySink>());
    expect(locator<ServerParentGate>(), isA<ServerParentGate>());
    // One cubit per screen.
    final cubits = <Cubit<Object?>>[
      locator<HubCubit>(),
      locator<JoinCubit>(),
      locator<MapEditorCubit>(param1: 'm-1'),
      locator<HuntEditorCubit>(param1: const HuntEditorArgs(mapId: 'm-1')),
      locator<PlayCubit>(param1: const PlayArgs(huntId: 'h-1')),
      locator<ShareCubit>(param1: 'h-1'),
    ];
    expect(locator<HubCubit>(), isNot(same(cubits.first)));
    for (final cubit in cubits) {
      await cubit.close();
    }
  });
}
