class ApiPaths {
  static const String signup = "/auth/signup";
  static const String checkAvailability = "/auth/check-availability";
  static const String refreshToken = "/auth/refresh-token";
  static const String signin = "/auth/login";
  static const String findUserById = "/user/";
  static const String updateUser = "/user";
  static const String deleteAccount = "/user/me";
  static const String recordConsent = "/user/consent";
  static const String fairyTales = "/fairy-tales";
  static const String fairyTaleById = "/fairy-tales/";
  static const String dongengCategories = "/dongeng-categories";
  static const String forgotPassword = "/forgot-password";
  static const String resendVerification = "/auth/resend-verification";
  // Masuk dengan Google and sign-in methods.
  static const String googleSignIn = "/auth/google";
  static const String googleLink = "/auth/google/link";
  static const String googleCompleteSignup = "/auth/complete-signup";
  static const String reauth = "/auth/reauth";
  static const String loginMethods = "/user/login-methods";
  static const String loginMethodGoogle = "/user/login-methods/google";
  static String loginMethod(String provider) => "/user/login-methods/$provider";
  static const String userPassword = "/user/password";
  static const String arModelById = "/ar/cards/";
  static const String arCards = "/ar/cards";
  static const String arCategories = "/ar/categories";
  static const String arPrintablePdf = "/ar/printable-pdf";
  static const String paymentCreate = "/payment/create";
  static const String paymentCreateProduct = "/payment/create-product";
  static const String paymentPlayCreate = "/payment/play/create";
  static const String paymentPlayCreateProduct = "/payment/play/create-product";
  static const String paymentPlayVerify = "/payment/play/verify";
  static const String paymentPlayReportExternal =
      "/payment/play/report-external";
  static const String banners = "/banners";
  static const String categories = "/categories";
  static const String dongengHistory = "/fairy-tales/history";
  static String dongengPlay(String id) => "/fairy-tales/$id/play";
  static const String premiumPacks = "/premium/packs";
  static const String orders = "/orders";
  static String orderById(String id) => "/orders/$id";
  static String orderVerify(String id) => "/orders/$id/verify";
  // Keranjang Belanja.
  static const String cart = "/cart";
  static const String cartItems = "/cart/items";
  static String cartItem(String productId) => "/cart/items/$productId";
  static const String entitlements = "/entitlements";
  static const String featureFlags = "/app/feature-flags";
  static const String notificationToken = "/notifications/token";
  static const String notificationPreferences = "/notifications/preferences";
  static String notificationRead(String id) => "/notifications/$id/read";
  static String report(String childId) => "/children/$childId/report";
  static String reportHuruf(String childId) =>
      "/children/$childId/report/huruf";
  static String reportAngka(String childId) =>
      "/children/$childId/report/angka";
  static String playEvents(String childId) => "/children/$childId/play-events";
  static String childGrowth(String childId) => "/children/$childId/growth";
  static String growthMeasurements(String childId) =>
      "/children/$childId/growth/measurements";
  static String growthMeasurement(String childId, String id) =>
      "/children/$childId/growth/measurements/$id";
  static String growthMeasurementRestore(String childId, String id) =>
      "/children/$childId/growth/measurements/$id/restore";

  // Belajar Huruf
  static const String bhPack = "/bh/pack";
  static String bhQuota(String childId) => "/children/$childId/bh/quota";
  static String bhHunts(String childId) => "/children/$childId/bh/hunts";
  static String bhChecks(String childId) => "/children/$childId/bh/checks";
  static String bhServerCheck(String childId) =>
      "/children/$childId/bh/checks/server";
  static String bhCheckReport(String childId, String checkId) =>
      "/children/$childId/bh/checks/$checkId/report";
  static String bhKamus(String childId) => "/children/$childId/bh/kamus";
  static String bhKamusExport(String childId) =>
      "/children/$childId/bh/kamus/export";
  static String bhReport(String childId) => "/children/$childId/bh/report";
  static const String hurufManifest = "/learn/huruf/manifest";
  static String hurufLetter(String id) => "/learn/huruf/letters/$id";
  static String hurufProgress(String childId) =>
      "/children/$childId/huruf/progress";
  static String hurufLetterProgress(String childId, String letterId) =>
      "/children/$childId/huruf/progress/$letterId";
  static const String angkaManifest = "/learn/angka/manifest";
  static String angkaNumber(int value) => "/learn/angka/numbers/$value";
  static String angkaLevel(String id) => "/learn/angka/levels/$id";
  static String angkaProgress(String childId) =>
      "/children/$childId/angka/progress";
  static String angkaSessions(String childId) =>
      "/children/$childId/angka/sessions";
  static String angkaSession(String childId, String sessionId) =>
      "/children/$childId/angka/sessions/$sessionId";
  static String angkaSessionComplete(String childId, String sessionId) =>
      "/children/$childId/angka/sessions/$sessionId/complete";
  static String angkaTracingComplete(String childId, int digit) =>
      "/children/$childId/angka/tracing/$digit/complete";
  static String angkaReport(String childId) =>
      "/children/$childId/angka/report";

  // Momen Tumbuh
  static const String momenDevices = "/momen/devices";
  static String momenDevice(String id) => "/momen/devices/$id";
  static String momenDeviceApprove(String id) => "/momen/devices/$id/approve";
  static String momenDeviceReject(String id) => "/momen/devices/$id/reject";
  static const String momenDriveAccount = "/momen/devices/me/drive-account";
  static const String momenKeys = "/momen/keys";
  static const String momenRecovery = "/momen/recovery";
  static const String momenRecords = "/momen/records";
  static String momenRecord(String id) => "/momen/records/$id";
  static String momenLetterLock(String id) => "/momen/letters/$id/lock";
  static String momenLetterKey(String id) => "/momen/letters/$id/key";
  static const String momenDriveLink = "/momen/drive-link";
  static const String momenHeartbeat = "/momen/heartbeat";
  static const String momenContent = "/momen/content";
  static const String momenEvents = "/momen/events";
  static String momenSettings(String childId) =>
      "/children/$childId/momen/settings";

  // Parent gate (server).
  static const String parentGateChallenge = "/parent-gate/challenge";
  static const String parentGateVerify = "/parent-gate/verify";

  // Peta Petualangan.
  static const String ppPackLatest = "/pp/packs/latest";
  static const String ppTemplates = "/pp/templates";
  static const String ppIdeas = "/pp/ideas";
  static const String ppRiddles = "/pp/riddles";
  static const String ppMaps = "/pp/maps";
  static String ppMap(String id) => "/pp/maps/$id";
  static String ppMapHunts(String id) => "/pp/maps/$id/hunts";
  static String ppHunt(String id) => "/pp/hunts/$id";
  static String ppHuntReady(String id) => "/pp/hunts/$id/ready";
  static String ppHuntPlays(String id) => "/pp/hunts/$id/plays";
  static String ppHuntShares(String id) => "/pp/hunts/$id/shares";
  static String ppClueVoice(String id) => "/pp/clues/$id/voice";
  static String ppMedia(String token) => "/pp/media/$token";
  static String ppPlayProgress(String id) => "/pp/plays/$id/progress";
  static String ppPlayFinish(String id) => "/pp/plays/$id/finish";
  static const String ppTrophies = "/pp/trophies";
  static const String ppShares = "/pp/shares";
  static String ppShare(String id) => "/pp/shares/$id";
  static String ppShareCode(String id) => "/pp/shares/$id/code";
  static String ppShareInvites(String id) => "/pp/shares/$id/invites";
  static String ppMemberApprove(String id, String memberId) =>
      "/pp/shares/$id/members/$memberId/approve";
  static String ppMemberDecline(String id, String memberId) =>
      "/pp/shares/$id/members/$memberId/decline";
  static const String ppShareLookup = "/pp/shares/lookup";
  static const String ppShareJoin = "/pp/shares/join";
  static const String ppSharesReceived = "/pp/shares/received";
  static String ppShareAccept(String id) => "/pp/shares/$id/accept";
  static String ppShareLeave(String id) => "/pp/shares/$id/leave";
  static String ppShareSnapshot(String id) => "/pp/shares/$id/snapshot";
  static String ppSharePlays(String id) => "/pp/shares/$id/plays";
  static const String ppFamilyLinks = "/pp/family-links";
  static String ppFamilyLink(String id) => "/pp/family-links/$id";
}
