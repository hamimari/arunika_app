import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_timeline_cubit.dart';
import 'package:arunika_app/features/momen/bloc/quick_save_prompt_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/auth/consent_gate.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/storage/SecureStorageToken.dart';
import 'package:arunika_app/data/models/purchasable_item.dart';
import 'package:arunika_app/data/models/response/dongeng_response.dart';
import 'package:arunika_app/data/repositories/auth_repository.dart';
import 'package:arunika_app/data/repositories/fairy_tales_repository.dart';
import 'package:arunika_app/data/repositories/growth_repository.dart';
import 'package:arunika_app/data/repositories/angka_repository.dart';
import 'package:arunika_app/data/repositories/huruf_repository.dart';
import 'package:arunika_app/presentation/screens/angka/angka_cubit.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_cubit.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:arunika_app/presentation/navigation/signup_navigator.dart';
import 'package:arunika_app/presentation/screens/animal_detail/animal_detail_screen.dart';
import 'package:arunika_app/presentation/screens/arscanner/ar_scan_shell.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:arunika_app/features/report/bloc/learning_report_cubit.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/report/ui/play_time_scope.dart';
import 'package:arunika_app/features/report/ui/tumbuh_screen.dart';
import 'package:arunika_app/presentation/screens/consent/consent_screen.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_screen.dart';
import 'package:arunika_app/presentation/screens/dongeng/dongeng_list_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/dongeng_list_event.dart';
import 'package:arunika_app/presentation/screens/dongeng/new_dongeng_list_screen.dart';
import 'package:arunika_app/presentation/screens/forgotpassword/forgot_password_bloc.dart';
import 'package:arunika_app/presentation/screens/forgotpassword/forgot_password_screen.dart';
import 'package:arunika_app/presentation/screens/home/new_home_screen.dart';
import 'package:arunika_app/presentation/screens/landing/new_landing_screen.dart';
import 'package:arunika_app/presentation/screens/payment/payment_screen.dart';
import 'package:arunika_app/presentation/screens/payment_history/payment_history_screen.dart';
import 'package:arunika_app/presentation/screens/premium/premium_upgrade_screen.dart';
import 'package:arunika_app/presentation/screens/profile/profile_bloc.dart';
import 'package:arunika_app/presentation/screens/profile/profile_event.dart';
import 'package:arunika_app/presentation/screens/profile/profile_screen.dart';
import 'package:arunika_app/presentation/screens/reward/reward_screen.dart';
import 'package:arunika_app/presentation/screens/signin/signin_bloc.dart';
import 'package:arunika_app/presentation/screens/signin/signin_screen.dart';
import 'package:arunika_app/presentation/screens/signup/terms_and_condition_screen.dart';
import 'package:arunika_app/presentation/screens/signup/trial_screen.dart';
import 'package:arunika_app/presentation/screens/signup/signup_bloc.dart';
import 'package:arunika_app/presentation/screens/signup/parent_signup_success_screen.dart';
import 'package:arunika_app/presentation/screens/signup/privacy_policy_screen.dart';
import 'package:arunika_app/presentation/screens/unlock_success/unlock_success_screen.dart';
import 'package:arunika_app/presentation/screens/vocab/collection_screen.dart';
import 'package:arunika_app/presentation/screens/widgets/parental_gate_guard.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:arunika_app/core/auth/session_starter.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/account_security/account_security_screen.dart';
import 'package:arunika_app/presentation/screens/account_security/login_methods_cubit.dart';
import 'package:arunika_app/presentation/screens/google/complete_profile_screen.dart';
import 'package:arunika_app/presentation/screens/google/complete_signup_cubit.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:arunika_app/presentation/screens/cart/cart_result_screen.dart';
import 'package:arunika_app/presentation/screens/cart/cart_screen.dart';

final authNotifier = locator<AuthNotifier>();

class AppRouter {
  static final GoRouter router = GoRouter(
    refreshListenable: authNotifier,
    initialLocation: '/',
    routes: [
      // ── Root redirect ──────────────────────────────────────────────────────
      GoRoute(
        path: '/',
        redirect: (context, state) async {
          final token = await SecureTokenStorage.getToken();
          final isLoggedIn = token != null && token.isNotEmpty;
          if (!isLoggedIn) return '/landing';
          return '/shell';
        },
      ),

      // ── Landing ────────────────────────────────────────────────────────────
      GoRoute(path: '/landing', builder: (_, __) => const NewLandingScreen()),

      // ── Re-consent (UU PDP) ────────────────────────────────────────────────
      GoRoute(path: '/consent', builder: (_, __) => const ConsentScreen()),

      // ── Main Shell (Beranda · Belajar · Tumbuh · Profil) ──────────────────
      GoRoute(
        path: '/shell',
        // Sends a user whose consent is missing or outdated to /consent.
        redirect: (context, state) => ConsentGate.redirect(),
        builder: (context, state) {
          final flags = locator<FeatureFlagsNotifier>();
          return MultiBlocProvider(
            providers: [
              // Shared by the Tumbuh tab and the Beranda growth card.
              BlocProvider(
                create: (_) => GrowthCubit(
                  repository: locator<GrowthRepository>(),
                  enabled: () =>
                      authNotifier.isLoggedIn && flags.growthTrackingEnabled,
                  trigger: Listenable.merge([authNotifier, flags]),
                ),
              ),
              // Shared by Tumbuh › Belajar and the Beranda "Minggu ini".
              BlocProvider(
                lazy: false,
                create: (_) => LearningReportCubit(
                  repository: locator<ReportRepository>(),
                  enabled: () => authNotifier.isLoggedIn && flags.reportEnabled,
                  trigger: Listenable.merge([authNotifier, flags]),
                ),
              ),
              // Momen Tumbuh: timeline, quick-save prompts and device setup.
              BlocProvider(
                create: (_) => MomenSetupCubit(
                  api: locator<MomenApi>(),
                  keyring: locator<MomenKeyring>(),
                  crypto: locator<MomenCrypto>(),
                  repo: locator<MomenRepository>(),
                  sync: locator<MomenSyncController>(),
                  drive: locator<DriveBackup>(),
                ),
              ),
              BlocProvider(
                create: (ctx) => MomentTimelineCubit(
                  repo: locator<MomenRepository>(),
                  content: locator<MomenContentRepository>(),
                  sync: locator<MomenSyncController>(),
                  enabled: () => authNotifier.isLoggedIn && flags.momenEnabled,
                  drive: locator<DriveBackup>(),
                ),
              ),
              BlocProvider(
                create: (ctx) => QuickSavePromptCubit(
                  repo: locator<MomenRepository>(),
                  enabled: () => authNotifier.isLoggedIn && flags.momenEnabled,
                  ready: () =>
                      ctx.read<MomenSetupCubit>().state.step ==
                      MomenSetupStep.ready,
                  events: locator<MomenEventQueue>(),
                ),
              ),
              // Shared by Belajar Huruf and the Beranda "Lanjutkan belajar".
              BlocProvider(
                create: (_) => HurufCubit(
                  repository: locator<HurufRepository>(),
                  enabled: () =>
                      authNotifier.isLoggedIn && flags.belajarHurufEnabled,
                  trigger: Listenable.merge([authNotifier, flags]),
                ),
              ),
              // Shared by Belajar Angka and the Beranda "Lanjutkan belajar".
              BlocProvider(
                create: (_) => AngkaCubit(
                  repository: locator<AngkaRepository>(),
                  enabled: () =>
                      authNotifier.isLoggedIn && flags.belajarAngkaEnabled,
                  trigger: Listenable.merge([authNotifier, flags]),
                ),
              ),
            ],
            child: Builder(
              builder: (context) => MainShell(
                key: MainShell.shellKey,
                homeScreen: const NewHomeScreen(),
                kartuArBuilder: (_, categoryId) =>
                    CollectionScreen(initialCategoryId: categoryId),
                dongengBuilder: (_, highlightProductId) => BlocProvider(
                  create: (_) =>
                      DongengListBloc(
                        repository: locator<FairyTalesRepository>(),
                      )..add(
                        LoadDongengList(highlightProductId: highlightProductId),
                      ),
                  child: const NewDongengListScreen(),
                ),
                tumbuhScreen: const TumbuhScreen(),
                profileScreen: BlocProvider(
                  create: (_) =>
                      ProfileBloc(repository: locator<UserRepository>())
                        ..add(ProfileInitial()),
                  child: const ProfileScreen(),
                ),
                // Profile edits can change growth categories; refresh when
                // the parent comes back to Tumbuh.
                onTabChanged: (tab) {
                  if (tab == MainShellTab.tumbuh) {
                    context.read<GrowthCubit>().load();
                    context.read<LearningReportCubit>().load();
                  }
                },
              ),
            ),
          );
        },
      ),

      // ── Auth flow ──────────────────────────────────────────────────────────
      // SignupNavigator is self-contained: it owns a BlocProvider<SignupBloc>
      // and an inner Navigator for the multi-step signup flow. This avoids the
      // ShellRoute nested-navigator context mismatch that caused
      // "Provider<SignupBloc> not found" when pushing from dialogs.
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupNavigator(),
      ),

      GoRoute(
        path: '/signin',
        builder: (context, state) => BlocProvider(
          create: (_) => SigninBloc(
            repository: locator<AuthRepository>(),
            userRepository: locator<UserRepository>(),
          ),
          child: const SignInScreen(),
        ),
      ),
      GoRoute(
        path: '/parent-signup-success',
        builder: (context, state) => BlocProvider(
          create: (_) => SignupBloc(repository: locator<AuthRepository>()),
          child: const ParentRegistrationSuccessScreen(),
        ),
      ),
      GoRoute(
        path: '/trial',
        builder: (context, state) => BlocProvider(
          create: (_) => SignupBloc(repository: locator<AuthRepository>()),
          child: const TrialScreen(),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => BlocProvider(
          create: (_) =>
              ForgotPasswordBloc(repository: locator<AuthRepository>()),
          child: const ForgotPasswordScreen(),
        ),
      ),
      // ── Masuk dengan Google ────────────────────────────────────────────────
      // Lengkapi profil for a new Google user; `extra` is the
      // GoogleNeedsProfile from POST /auth/google. Without it (e.g. a
      // restored route) there is no ticket, so go back to sign-in.
      GoRoute(
        path: '/complete-profile',
        redirect: (context, state) =>
            state.extra is GoogleNeedsProfile ? null : '/signin',
        builder: (context, state) => BlocProvider(
          create: (_) => CompleteSignupCubit(
            profile: state.extra! as GoogleNeedsProfile,
            repository: locator<GoogleAuthRepository>(),
            startSession: locator<SessionStarter>().start,
          ),
          child: const CompleteProfileScreen(),
        ),
      ),
      GoRoute(
        path: '/account-security',
        builder: (context, state) => BlocProvider(
          create: (_) => LoginMethodsCubit(
            repository: locator<GoogleAuthRepository>(),
            google: locator<GoogleIdTokenProvider>(),
          )..load(),
          child: const AccountSecurityScreen(),
        ),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) => const TermsAndConditionsScreen(),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),

      // ── Dongeng player (keep unchanged) ────────────────────────────────────
      GoRoute(
        path: '/dongeng-player',
        builder: (context, state) {
          final dongeng = state.extra as DongengResponse;
          return PlayTimeScope(
            feature: 'dongeng',
            child: BlocProvider(
              create: (_) => DongengDetailBloc(dongeng: dongeng),
              child: DongengDetailScreen(dongeng: dongeng),
            ),
          );
        },
      ),

      // ── Animal detail ──────────────────────────────────────────────────────
      GoRoute(
        path: '/animal-detail',
        builder: (context, state) {
          final animal = state.extra as AnimalData;
          return AnimalDetailScreen(animal: animal);
        },
      ),

      // ── AR scan shell ──────────────────────────────────────────────────────
      GoRoute(
        path: '/ar-scan',
        redirect: (_, __) =>
            locator<FeatureFlagsNotifier>().qrScanEnabled ? null : '/shell',
        builder: (_, __) => const ArScanShell(),
      ),

      // ── Reward screen ──────────────────────────────────────────────────────
      GoRoute(
        path: '/reward',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return RewardScreen(
            animalName: extra?['animalName'] as String? ?? 'Hewan',
            stars: extra?['stars'] as int? ?? 10,
          );
        },
      ),

      // ── Standalone Koleksi with optional category filter ──────────────────
      GoRoute(
        path: '/koleksi',
        builder: (context, state) {
          final categoryId = state.uri.queryParameters['categoryId'];
          return CollectionScreen(initialCategoryId: categoryId);
        },
      ),

      // ── Premium upgrade ────────────────────────────────────────────────────
      // Gated by ParentalGateGuard — Families Policy requires a parental
      // gate in front of purchase entry points in a children's app.
      GoRoute(
        path: '/premium',
        builder: (_, state) {
          final subscriptionOnly = state.extra as bool? ?? false;
          return ParentalGateGuard(
            child: PremiumUpgradeScreen(subscriptionOnly: subscriptionOnly),
          );
        },
      ),

      // ── Payment ────────────────────────────────────────────────────────────
      GoRoute(
        path: '/payment',
        builder: (context, state) {
          final item = state.extra as PurchasableItem;
          return ParentalGateGuard(child: PaymentScreen(item: item));
        },
      ),

      // ── Keranjang Belanja ──────────────────────────────────────────────────
      // Browsing the cart needs no gate; "Bayar" shows the parental gate
      // every time (see CartCheckout).
      GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
      GoRoute(
        path: '/cart/result',
        builder: (_, state) =>
            CartResultScreen(args: state.extra as CartResultArgs),
      ),

      // ── Payment history ────────────────────────────────────────────────────
      GoRoute(
        path: '/payment-history',
        builder: (_, __) => const PaymentHistoryScreen(),
      ),

      // ── Unlock success ─────────────────────────────────────────────────────
      GoRoute(
        path: '/unlock-success',
        builder: (context, state) {
          final item = state.extra as PurchasableItem;
          return UnlockSuccessScreen(item: item);
        },
      ),
    ],
  );
}
