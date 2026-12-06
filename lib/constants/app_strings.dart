class AppStrings {
  // App name
  static const String appName = 'Arunika World';

  // Landing / Welcome
  static const String welcomeHeading = 'Bring Animals to Life!';
  static const String welcomeSubtitle = 'Scan, learn, explore, and play!';
  static const String btnExplore = "Ayo Daftar";
  static const String btnTryDemo = 'Coba Demo';

  // Load-failure screens (ErrorRetryView)
  static const String retry = 'Coba lagi';
  static const String back = 'Kembali';
  static const String loadErrorHint =
      'Periksa koneksi internetmu, lalu coba lagi.';

  // Bottom Nav
  static const String navHome = 'Beranda';
  static const String navBelajar = 'Belajar';
  static const String navTumbuh = 'Tumbuh';
  static const String navParent = 'Profil';
  // Cards on the Belajar hub (formerly bottom-nav tabs).
  static const String navCollection = 'Kartu AR';
  static const String navDongeng = 'Dongeng';
  static const String belajarSubtitle = 'Pilih petualangan belajar hari ini!';

  // Belajar Huruf
  static const String hurufCardTitle = 'Huruf';
  static const String hurufCardDescription = 'Kenal huruf A sampai Z';
  static const String hurufTitle = 'Belajar Huruf';
  static const String hurufSubtitle = 'Kenal huruf A sampai Z';
  static const String hurufContinue = 'Lanjutkan belajar';
  static const String hurufAll = 'Semua Huruf';
  static String hurufDoneCount(int done, int total) =>
      '$done dari $total selesai';
  static const String hurufKenali = 'Kenali';
  static const String hurufTebalkan = 'Tebalkan';
  static String hurufLetterTitle(String upper) => 'Huruf $upper';
  static const String hurufListenSound = 'Dengar bunyi';
  static String hurufTraceTitle(String letter) => 'Tebalkan huruf $letter';
  static const String hurufTraceHint = 'Ikuti angka dan panah';
  static const String hurufRepeat = 'Ulangi';
  static const String hurufFinish = 'Selesai';
  static const String hurufNextTebalkan = 'Lanjut ke Tebalkan';
  static const String hurufLowerNow = 'Sekarang huruf kecilnya!';
  static const String hurufTraceStart =
      'Taruh jarimu di titik 1, lalu ikuti jalannya.';
  static const String hurufTraceGood = 'Bagus, terus ikuti titik-titiknya.';
  static const String hurufTraceKeepGoing =
      'Teruskan sampai semua garis selesai, ya.';
  static String hurufTraceDone(String upper) =>
      'Rapi sekali! Huruf $upper sudah jadi.';
  static String hurufSuccessBody(String upper) =>
      'Kamu berhasil menebalkan huruf $upper.';
  static const String firstTryBadge = 'Benar di percobaan pertama';
  static const String angkaFirstTryLabel = 'benar pertama';
  static String hurufNextLetter(String upper) => 'Lanjut ke huruf $upper';
  static const String hurufBackToList = 'Kembali ke daftar huruf';
  static const String hurufTraceAgain = 'Tebalkan lagi';
  static const String hurufUnlockAll = 'Buka semua huruf';
  static const String hurufTryAgain = 'Coba lagi';
  static const String hurufShowExample = 'Lihat contoh';
  static const String hurufHintLabel = 'Petunjuk:';
  static String hurufReasonOffPath(String upper) =>
      'Garisnya keluar dari jalur huruf $upper.';
  static const String hurufReasonTooShort = 'Garisnya belum sampai ujung.';
  static const String hurufReasonWrongDirection = 'Arah garisnya terbalik.';
  static const String hurufLoadError = 'Huruf belum bisa dimuat.';
  static const String hurufAudioRetry = 'Putar ulang';
  static const String hurufNoChild =
      'Tambahkan data si kecil di Profil untuk mulai belajar huruf.';
  static const String hurufEmpty = 'Huruf segera hadir!';

  // Belajar Angka
  static const String angkaCardTitle = 'Angka';
  static const String angkaCardDescription =
      'Kenal angka, hitung benda, jawab soal';
  static const String angkaCardAction = 'Mulai';
  static const String angkaTitle = 'Belajar Angka';
  static const String angkaSubtitle = 'Kenal angka dan berhitung, yuk!';
  static const String angkaKenalTitle = 'Kenal Angka';
  static const String angkaKenalSubtitle = 'Ketuk angka untuk dengar bunyinya';
  static const String angkaHitungTitle = 'Hitung Benda';
  static const String angkaHitungSubtitle =
      'Hitung gambarnya, lalu ketik jawabannya';
  static String angkaLevelLabel(int n) => 'Level $n';
  static const String angkaStart = 'Mulai';
  static const String angkaContinue = 'Lanjut';
  static const String angkaPlayAgain = 'Main lagi';
  static String angkaAnswered(int answered, int total) =>
      '$answered/$total soal';
  static String angkaFinishFirst(int level) =>
      'Selesaikan Level $level untuk membuka';
  static const String angkaFree = 'Gratis';
  static String angkaQuestionHeader(int level, int q, int total) =>
      'Level $level · Soal $q dari $total';
  static const String angkaYourAnswer = 'Jawabanmu';
  static const String angkaCheck = 'Periksa';
  static const String angkaDelete = 'Hapus';
  static const String angkaListen = 'Dengar soal';
  static String angkaQuestionFallback(String benda) => 'Ada berapa $benda?';
  static String angkaSuccessBody(int n, String benda) =>
      'Ada $n $benda. Kamu pintar berhitung!';
  static String angkaRetryBody(int answer, String benda) =>
      'Jawabanmu $answer. Yuk, hitung ${benda}nya sekali lagi.';
  static const String angkaNextQuestion = 'Soal berikutnya';
  static const String angkaBackToMenu = 'Kembali ke menu';
  static const String angkaTryAgain = 'Coba lagi';
  static const String angkaListenAgain = 'Dengar soal lagi';
  static const String angkaLevelDoneTitle = 'Hore, level selesai!';
  static String angkaLevelDoneBody(int firstCorrect, int total) =>
      '$firstCorrect dari $total benar di percobaan pertama.';
  static const String angkaProvisional = 'Bintang disimpan saat online.';
  static const String angkaNextLevel = 'Level berikutnya';
  static const String angkaUnlockAll = 'Buka semua level';
  static const String angkaContinueLabel = 'ANGKA';
  static const String angkaLoadError = 'Angka belum bisa dimuat.';
  static const String angkaNoChild =
      'Tambahkan data si kecil di Profil untuk mulai belajar angka.';
  static const String angkaEmpty = 'Angka segera hadir!';
  static const String angkaPrevious = 'Angka sebelumnya';
  static const String angkaNext = 'Angka berikutnya';
  static String angkaStarsLabel(int n) => '$n dari 3 bintang';
  static String angkaRevealTitle(int n, String benda) => 'Ada $n $benda!';
  static String angkaNumberTitle(int n) => 'Angka $n';
  static const String angkaListenSound = 'Dengar bunyi';
  static String angkaTraceTitle(int n) => 'Tebalkan angka $n';
  static const String angkaTraceSubtitle = 'Ikuti titik dan panah';
  static const String angkaTraceStart =
      'Taruh jarimu di titik 1, lalu ikuti jalannya.';
  static const String angkaTraceGood = 'Bagus, terus ikuti titik-titiknya.';
  static String angkaTraceNextDigit(int d) =>
      'Bagus! Sekarang tebalkan angka $d.';
  static String angkaTraceDone(int n) => 'Rapi sekali! Angka $n sudah jadi.';
  static const String angkaTraceKeepGoing =
      'Teruskan sampai semua garis selesai, ya.';
  static const String angkaTraceRetryTitle = 'Belum selesai, ayo lanjut!';
  static const String angkaTraceRetryHint =
      'Mulai dari titik 1, lalu ikuti titik dan panah sampai ujung garis.';
  static const String angkaTraceContinue = 'Lanjut menebalkan';
  static const String angkaTraceReset = 'Ulangi';
  static const String angkaTraceFinish = 'Selesai';
  static const String angkaTraceAgain = 'Tebalkan lagi';
  static const String angkaTraceTitleDefault = 'Rapi sekali!';
  static const String angkaTraceBodyDefault =
      'Angka {n} sudah kamu tebalkan sendiri. Besok coba angka {next}, ya.';
  static String angkaRapiProgress(int n) => '$n dari 10 rapi';
  static const String angkaTebalkanCardTitle = 'Tebalkan angka';
  static const String angkaTebalkanAgeNote =
      'Tebalkan muncul mulai usia 4 tahun, karena jari anak 3 tahun biasanya belum siap menulis. Bisa diubah di Pengaturan Angka.';
  static const String angkaTebalkanUnavailable =
      'Panduan menebalkan angka ini belum tersedia.';
  static const String angkaKenalNewSubtitle = 'Ketuk angka untuk membukanya';
  static const String angkaReportTracing = 'Tebalkan angka';
  static const String angkaReportTracingNote =
      'Tidak dinilai dan tidak ada bintang. Angka terbalik wajar di usia ini dan tidak dihitung salah.';
  static String angkaRevealBody(int n) => n <= 3
      ? 'Kita hitung bersama: ${[for (var i = 1; i <= n; i++) i].join(', ')}'
      : 'Kita hitung bersama: 1, 2, 3… $n';
  static const String angkaPickLabel = 'Pilih jawaban';
  static const String angkaModePick = 'Pilih jawaban';
  static const String angkaModePad = 'Ketik angka';
  static String angkaAgeGroupLabel(int age) =>
      age >= 6 ? 'Usia 6 tahun ke atas' : 'Usia $age tahun';
  static String angkaAgeBadge(int age) => age >= 6 ? '6+' : '$age';
  static String angkaAgeGroupLevels(int first, int last, int max) =>
      '${first == last ? 'Level $first' : 'Level $first–$last'} · berhitung sampai $max';
  static String angkaStageStars(int earned, int max) =>
      '$earned dari $max bintang';
  static const String angkaGroupEasier = 'Lebih mudah, boleh dimainkan';
  static String angkaGroupLocked(int level) =>
      'Selesaikan Level $level untuk membuka';
  static String angkaStartsAt(String child, int? age, int level) => age == null
      ? 'Mulai dari Level $level'
      : 'Disarankan untuk $child ($age th): mulai Level $level';
  static const String angkaPremiumLocked = 'Akses Premium';
  static String angkaGroupDoneTitle(String child, int max) =>
      '$child sudah bisa menghitung sampai $max!';
  static String angkaGroupDoneBody(int nextAge) =>
      'Level untuk ${nextAge >= 6 ? 'usia 6 tahun ke atas' : 'usia $nextAge tahun'} sekarang terbuka.';
  static String angkaStartLevel(int level) => 'Mulai Level $level';
  static const String angkaLater = 'Nanti saja';
  static String angkaLayoutLabel(String layout) => switch (layout) {
    'row' => 'Berjajar',
    'dice' => 'Pola dadu',
    'two_rows' => 'Dua baris',
    'scatter' => 'Tersebar',
    'circle' => 'Melingkar',
    'ten_frame' => 'Kotak sepuluh',
    'mixed' => 'Ada benda lain',
    _ => layout,
  };
  static const String angkaNewPrefix = 'Baru: ';
  static String angkaNewRange(int max) => 'sampai $max';
  static const String angkaNewDistractors = 'ada benda lain';
  static const String angkaNewNoDistractors = 'tanpa benda lain';
  static const String angkaReportTitle = 'Laporan Angka';
  static String angkaReportEyebrow(String child) => 'Tumbuh › Belajar · $child';
  static String angkaReportLevel(int level, int age) =>
      'Sekarang di Level $level (untuk ${age >= 6 ? 'usia 6+' : 'usia $age'})';
  static String angkaReportStageRange(int max) => 'Menghitung sampai $max';
  static String angkaReportStageRangeFrom(int min, int max) =>
      'Menghitung $min sampai $max';
  static const String angkaReportLevelsDone = 'level selesai';
  static const String angkaReportStars = 'bintang';
  static const String angkaReportDays = 'main minggu ini';
  static const String angkaReportPerCount = 'Ketepatan per jumlah';
  static const String angkaReportPerCountNote =
      'Benar pada percobaan pertama · 14 hari terakhir';
  static const String angkaReportFluent = 'Lancar';
  static const String angkaReportAlmost = 'Hampir';
  static const String angkaReportPractice = 'Perlu latihan';
  static const String angkaReportNoData = 'Belum dicoba';
  static String angkaReportWeak(String child, String counts) =>
      '$child masih sering keliru menghitung $counts. Angka ini akan lebih sering muncul di soal berikutnya.';
  static const String angkaReportModes = 'Cara menjawab';
  static const String angkaReportModePick = 'Pilih dari 3 angka';
  static const String angkaReportModePad = 'Ketik angka sendiri';
  static String angkaReportLevels(List<int> levels) => levels.isEmpty
      ? ''
      : levels.length == 1
      ? 'Level ${levels.first}'
      : 'Level ${levels.first}–${levels.last}';
  static String angkaReportModeNote(String child) =>
      'Wajar kalau ketepatan turun saat mulai mengetik angka: $child sekarang juga harus mengenali bentuk angkanya.';
  static const String angkaReportTipTitle = 'Coba di rumah';
  static const String angkaReportEmpty =
      'Belum ada jawaban dalam 14 hari terakhir. Ajak si kecil bermain Hitung Benda, yuk!';
  static const String angkaReportError = 'Laporan belum bisa dimuat.';
  static const String belajarReportCardTitle = 'Belajar';
  static const String belajarReportCardBody =
      'Lihat perkembangan berhitung si kecil';

  // Home
  static const String homeGreeting = 'Halo, Selamat Datang! 👋';
  static const String homeGreetingName = 'Halo, ';
  static const String quickActionScan = 'Scan Mulai AR';
  static const String quickActionCollection = 'Koleksiku';
  static const String quickActionDongeng = 'Dongeng';
  static const String printableBanner = 'Unduh Kartu Printable';
  static const String printableBannerSub = 'Cetak & gunakan untuk AR!';

  // Collection
  static const String collectionTitle = 'Kartu AR';
  static const String filterAll = 'Semua';
  static const String filterTernak = 'Hewan Ternak';
  static const String filterHutan = 'Hutan';
  static const String filterLaut = 'Laut';

  // Animal Detail
  static const String funFactTitle = 'Fakta Seru 🐾';
  static const String btnScanAR = 'Scan di AR';
  static const String btnSound = 'Suara';
  static const String btnShare = 'Bagikan';

  // Dongeng
  static const String dongengTitle = 'Dongeng';
  static const String dongengFeatured = 'Cerita Pilihan';
  static const String dongengPopular = 'Cerita Populer';
  static const String dongengSeeAll = 'Lihat Semua';
  static const String btnReadNow = 'Baca Sekarang';
  static const String badgePremium = 'Premium';
  static const String dongengFeaturedBadge = 'Pilihan minggu ini';

  // Purchase actions on cards and list rows
  static const String btnBuy = 'Beli';
  static const String btnRead = 'Baca';
  static const String btnOpenAr = 'Buka AR';
  static const String badgeOwned = 'Dimiliki';
  static const String freeCaption = 'Gratis';

  // AR
  static const String arScanGuide = 'Arahkan kamera ke kartu AR';
  static const String arBtnInfo = 'Info';
  static const String arBtnSound = 'Suara';
  static const String arBtnDance = 'Tari';
  static const String arBtnEat = 'Makan';
  static const String funFactDialogTitle = 'Tahukah kamu?';

  // Reward
  static const String rewardHeading = '+10 ⭐';
  static const String rewardSubtitle = 'Kamu berhasil scan hewan baru!';
  static const String btnViewCollection = 'Lihat Koleksiku';

  // Premium
  static const String premiumTitle = 'Upgrade Premium';
  static const String premiumTabContent = 'Paket Konten';
  static const String premiumTabSubscription = 'Langganan';
  static const String badgeBestValue = 'BEST VALUE';

  // Payment
  static const String paymentTitle = 'Pembayaran';
  static const String paymentTotal = 'Total Pembayaran';
  static const String btnPayNow = 'Bayar Sekarang 🔒';

  // Unlock Success
  static const String unlockSuccessHeading = 'Yeay! 🎉';
  static const String unlockSuccessSubtitle = 'Konten premium berhasil dibuka!';
  static const String btnStartExplore = 'Mulai Jelajah';

  // General
  static const String locked = 'Terkunci';
  static const String unlocked = 'Terbuka';

  // ── Laporan Orang Tua ──────────────────────────────────────────────────────
  static const String reportTumbuh = 'Tumbuh';
  static const String reportSegmentGrowth = 'Pertumbuhan';
  static const String reportSegmentLearning = 'Belajar';
  static const String reportSegmentMomen = 'Momen';
  static const String reportPrevWeek = 'Minggu sebelumnya';
  static const String reportNextWeek = 'Minggu berikutnya';
  static const String reportThisWeek = 'Minggu ini';
  static const String reportLastWeek = 'Minggu lalu';
  static String reportUpdated(String when) => 'Diperbarui $when';
  static const String reportOffline = 'offline';
  static const String reportPlayTime = 'waktu main';
  static const String reportMinutesUnit = ' mnt';
  static const String reportActiveDaysOfSeven = 'hari aktif dari 7';
  static const String reportDevices = 'perangkat';
  static const String reportFavourite = 'Paling suka: ';
  static const String reportPlayedOn = 'Dimainkan di';
  static const String reportMinutesAfterUpdate =
      'Waktu main dihitung setelah aplikasi diperbarui.';
  static String reportMinutesSince(String date) =>
      'Waktu main mulai dihitung $date.';
  static const String reportNoActivity =
      'Belum ada kegiatan belajar minggu ini.';
  static const String reportSection = 'PERKEMBANGAN BELAJAR';
  static const String reportHuruf = 'Huruf';
  static const String reportAngka = 'Angka';
  static String reportStrongLetters(int n) => '$n dari 26 huruf lancar';
  static const String reportNotPlayed = 'Belum dimainkan minggu ini';
  static const String reportTipLocked = 'Saran tersedia di Akses Premium';
  static const String reportBannerBold =
      'Detail per huruf dan angka, serta saran mingguan';
  static const String reportInPremium = ' ada di Akses Premium.';
  static const String reportSummaryTitle = 'Ringkasan setiap Minggu 19.00';
  static const String reportSummaryBody =
      'Notifikasi singkat berisi waktu main dan benda yang ditemukan.';
  static const String reportSummaryOn = 'Ringkasan mingguan dinyalakan.';
  static const String reportSummaryOff = 'Ringkasan mingguan dimatikan.';
  static const String reportSummaryFailed =
      'Pengaturan belum tersimpan. Coba lagi.';
  static String reportNeverPlayed(String child) =>
      'Laporan muncul setelah $child bermain Huruf atau Angka.';
  static const String reportOpenBelajar = 'Buka Belajar';
  static const String reportLoadError = 'Laporan belum bisa dimuat.';
  static const String reportNeedsInternet =
      'Laporan butuh internet. Coba lagi nanti.';
  static String reportHurufTitle(String child) => 'Laporan huruf $child';
  static String reportForParents(String week) => 'Untuk Ayah Bunda · $week';
  static const String reportFound = 'benda ditemukan';
  static const String reportLettersRecognised = 'huruf awal dikenali';
  static const String reportWordsBuilt = 'kata disusun sendiri';
  static const String reportHurufLockBold =
      'Penguasaan huruf, tujuan PAUD, dan saran minggu depan';
  static const String reportSeePremium = 'Lihat Akses Premium';
  static const String reportMastery = 'Penguasaan huruf';
  static const String reportMasteryHint = 'ketuk huruf untuk detail';
  static const String reportStrong = 'Lancar';
  static const String reportNearly = 'Sedang belajar';
  static const String reportPractice = 'Belum';
  static const String reportGoals = 'Sesuai tujuan PAUD';
  static const String reportNextTip = 'Saran minggu depan';
  static const String reportAngkaLockBold =
      'Ketepatan per jumlah, cara menjawab, dan saran';
  static const String reportDaysPast = 'main minggu itu';
  static const String reportHomeLink = 'Lihat perkembangan';
  static const String reportHomeDays = 'hari aktif';
  static const String reportHomeMinutes = 'menit main';

  // Momen Tumbuh (the screens' copy lives in features/momen/ui)
  static const String momenSegment = 'Momen';
  static const String momenStorageRow = 'Penyimpanan Momen';
  static const String momenDeleteDriveNote =
      'Folder "arunika · Momen keluarga" tetap ada di Google Drive Anda dan tidak dihapus oleh arunika.';
}
