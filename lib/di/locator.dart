import 'package:arunika_app/data/api/ar_api.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_api.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:arunika_app/features/peta_petualangan/pp_di.dart';
import 'package:arunika_app/data/api/auth_api.dart';
import 'package:arunika_app/data/api/banner_api.dart';
import 'package:arunika_app/data/api/category_api.dart';
import 'package:arunika_app/data/api/dongeng_history_api.dart';
import 'package:arunika_app/data/api/fairy_tales_api.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/data/api/growth_api.dart';
import 'package:arunika_app/data/api/angka_api.dart';
import 'package:arunika_app/data/api/huruf_api.dart';
import 'package:arunika_app/data/api/notification_api.dart';
import 'package:arunika_app/data/api/order_api.dart';
import 'package:arunika_app/data/api/play_billing_api.dart';
import 'package:arunika_app/data/api/premium_pack_api.dart';
import 'package:arunika_app/data/api/user_api.dart';
import 'package:arunika_app/data/repositories/ar_repository.dart';
import 'package:arunika_app/data/repositories/auth_repository.dart';
import 'package:arunika_app/data/repositories/banner_repository.dart';
import 'package:arunika_app/data/repositories/category_repository.dart';
import 'package:arunika_app/data/repositories/dongeng_history_repository.dart';
import 'package:arunika_app/data/repositories/fairy_tales_repository.dart';
import 'package:arunika_app/data/repositories/growth_repository.dart';
import 'package:arunika_app/data/repositories/angka_repository.dart';
import 'package:arunika_app/data/repositories/huruf_repository.dart';
import 'package:arunika_app/data/repositories/order_repository.dart';
import 'package:arunika_app/data/repositories/premium_pack_repository.dart';
import 'package:arunika_app/data/repositories/profile_loader.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/services/billing_service.dart';
import 'package:arunika_app/services/google_play_billing_service.dart';
import 'package:arunika_app/services/push_notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter/widgets.dart';
import 'package:arunika_app/features/report/data/play_event_queue.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/data/report_api.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:dio/dio.dart';
import 'package:arunika_app/data/api/cart_api.dart';
import 'package:arunika_app/data/api/google_auth_api.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/core/auth/session_starter.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:arunika_app/core/cart/cart_notifier.dart';
import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_db.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_export.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';

final locator = GetIt.instance;

void setupLocator() {
  locator.registerLazySingleton(() => Dio());

  locator.registerLazySingleton(() => AuthRepository(AuthApi()));

  locator.registerLazySingleton(() => UserRepository(UserApi()));

  locator.registerLazySingleton(() => FairyTalesRepository(FairyTalesApi()));

  locator.registerLazySingleton(
    () => AuthNotifier(
      onLogout: () => locator<GoogleIdTokenProvider>().signOut(),
    ),
  );

  // Masuk dengan Google.
  locator.registerLazySingleton<GoogleIdTokenProvider>(
    () => PluginGoogleIdTokenProvider(),
  );
  locator.registerLazySingleton(() => GoogleAuthRepository(GoogleAuthApi()));
  locator.registerLazySingleton(
    () => SessionStarter(
      users: locator<UserRepository>(),
      auth: locator<AuthNotifier>(),
    ),
  );
  locator.registerFactory(
    () => GoogleSignInCubit(
      google: locator<GoogleIdTokenProvider>(),
      repository: locator<GoogleAuthRepository>(),
      startSession: locator<SessionStarter>().start,
    ),
  );
  locator.registerLazySingleton(() => ArRepository(ArApi()));
  locator.registerLazySingleton(() => BannerRepository(BannerApi()));
  locator.registerLazySingleton(() => CategoryRepository(CategoryApi()));
  locator.registerLazySingleton(
    () => DongengHistoryRepository(DongengHistoryApi()),
  );
  locator.registerLazySingleton(() => PremiumPackRepository(PremiumPackApi()));
  locator.registerLazySingleton(() => OrderRepository(OrderApi()));
  locator.registerLazySingleton(() => GrowthRepository(GrowthApi()));
  locator.registerLazySingleton(() => HurufRepository(HurufApi()));
  locator.registerLazySingleton(() => AngkaRepository(AngkaApi()));
  locator.registerLazySingleton(
    () => BhRepository(BhApi(), BhStorage(getApplicationDocumentsDirectory)),
  );
  locator.registerLazySingleton(
    () => ProfileLoader(
      locator<UserRepository>(),
      locator<AuthNotifier>(),
      onLoaded: (profile) =>
          locator<CartNotifier>().setSubscribed(profile.isSubscribed),
    ),
  );
  locator.registerLazySingleton(() => PlayBillingApi());
  locator.registerLazySingleton<BillingService>(
    () => GooglePlayBillingService(
      locator<PlayBillingApi>(),
      alternativeBillingAllowed: () =>
          locator<FeatureFlagsNotifier>().alternativeBillingEnabled,
    ),
  );
  locator.registerLazySingleton(() => FeatureFlagsNotifier(FeatureFlagApi()));
  // Laporan Orang Tua.
  locator.registerLazySingleton(() => ReportApi());
  locator.registerLazySingleton(() {
    final tracker = PlayTimeTracker(
      queue: PlayEventQueue(),
      enabled: () =>
          locator<AuthNotifier>().isLoggedIn &&
          locator<FeatureFlagsNotifier>().reportEnabled,
      childId: GrowthCubit.firstChildId,
      send: locator<ReportApi>().postPlayEvents,
    );
    WidgetsBinding.instance.addObserver(tracker);
    return tracker;
  });
  locator.registerLazySingleton(
    () => ReportRepository(
      api: locator<ReportApi>(),
      childId: GrowthCubit.firstChildId,
      tracker: locator<PlayTimeTracker>(),
    ),
  );
  // Momen Tumbuh.
  locator.registerLazySingleton(() => MomenDb());
  locator.registerLazySingleton(() => MomenCrypto());
  locator.registerLazySingleton(() => MomenKeyring(locator<MomenCrypto>()));
  locator.registerLazySingleton(
    () => MomenApi(deviceId: locator<MomenKeyring>().deviceId),
  );
  locator.registerLazySingleton(() => MomenMediaStore());
  locator.registerLazySingleton(
    () => MomenRepository(
      locator<MomenDb>(),
      deleteFiles: locator<MomenMediaStore>().deleteMoment,
    ),
  );
  locator.registerLazySingleton(() => DriveAuth());
  locator.registerLazySingleton(
    () => DriveBackup(
      auth: locator<DriveAuth>(),
      api: locator<MomenApi>(),
      repo: locator<MomenRepository>(),
      media: locator<MomenMediaStore>(),
      keyring: locator<MomenKeyring>(),
      crypto: locator<MomenCrypto>(),
      childName: (childId) async {
        final profile = await LocalProfileStorage.get();
        for (final c in profile?.children ?? const []) {
          if (c.id == childId) return c.name;
        }
        return 'Anak';
      },
    ),
  );
  locator.registerLazySingleton(
    () => MomenContentRepository(locator<MomenApi>()),
  );
  locator.registerLazySingleton(() => MomenEventQueue());
  locator.registerLazySingleton(() => PendingDevices());
  locator.registerLazySingleton(
    () => MomenExport(
      repo: locator<MomenRepository>(),
      store: locator<MomenMediaStore>(),
    ),
  );
  locator.registerLazySingleton(() {
    final sync = MomenSyncController(
      api: locator<MomenApi>(),
      repo: locator<MomenRepository>(),
      keyring: locator<MomenKeyring>(),
      crypto: locator<MomenCrypto>(),
      drive: locator<DriveBackup>(),
      enabled: () =>
          locator<AuthNotifier>().isLoggedIn &&
          locator<FeatureFlagsNotifier>().momenEnabled,
      onPendingDevices: (list) => locator<PendingDevices>().value = list,
      onRunDone: () async {
        await locator<MomenEventQueue>().flush(locator<MomenApi>());
        await locator<MomenContentRepository>().refresh();
      },
    );
    // Logging out stops the run; the local moments and keys stay for the
    // same account logging back in.
    locator<AuthNotifier>().addListener(() {
      if (!locator<AuthNotifier>().isLoggedIn) {
        sync.stop();
        locator<MomenRepository>().setKv(MomenSyncController.cursorKey, null);
      }
    });
    return sync;
  });
  // Peta Petualangan.
  registerPp(locator);
  locator.registerLazySingleton(() => CartApi());
  locator.registerLazySingleton(
    () => CartNotifier(
      locator<CartApi>(),
      locator<FeatureFlagsNotifier>(),
      locator<AuthNotifier>(),
    ),
  );
  locator.registerLazySingleton(
    () => PushNotificationService(
      FirebaseMessaging.instance,
      NotificationApi(),
      locator<AuthNotifier>(),
      locator<FeatureFlagsNotifier>(),
    ),
  );
}
