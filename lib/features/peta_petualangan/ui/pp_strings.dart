/// Indonesian copy of Peta Petualangan used in more than one place, and the
/// consent texts.
class PpStrings {
  static const title = 'Peta Petualangan';

  // LEGAL REVIEW REQUIRED (G6): every string from here to the end marker is
  // consent text for sharing between families and must be approved before
  // `pp_sharing` is turned on in production.
  static const shareSubtitle =
      'Untuk Ayah Bunda · hanya lewat aplikasi arunika';
  static const sharedTitle = 'Yang dibagikan';
  static const sharedMap = '✓ Gambar peta';
  static String sharedClues(int n) => '✓ $n petunjuk';
  static const sharedVoice = '✓ Rekaman suara';
  static const neverPhoto = '✕ Foto apa pun';
  static const neverAddress = '✕ Alamat, lokasi';
  static const neverFullName = '✕ Nama lengkap';
  static String showNickname(String nickname) =>
      'Tampilkan nama panggilan "$nickname"';
  static const nicknameOff = 'Mati: peta tampil sebagai "Peta dari teman"';
  static const codeTitle = 'Kode main bareng';
  static const codeHelp =
      'Orang tua teman memasukkan kode ini di aplikasi arunika mereka. '
      'Berlaku 24 jam, maksimal 5 keluarga. Kamu akan diminta menyetujui '
      'setiap keluarga.';
  static const accessEnds = 'Akses berakhir otomatis 7 hari setelah dibagikan.';
  static String joinNote(String from) =>
      'Perburuan ini dimainkan di rumah $from. Hanya gambar peta dan '
      'petunjuk yang dikirim, tanpa foto atau alamat.';
  // END LEGAL REVIEW REQUIRED (G6)

  static const pendingReview = 'Menunggu pemeriksaan tim arunika';

  /// The guest's view of a paused share.
  static const sharedUpdating =
      'Perburuan ini sedang diperbarui. Coba lagi nanti.';

  /// The owner's view of a paused share.
  static const sharePaused =
      'Sedang diperbarui: teman belum bisa memainkannya. Siapkan lagi '
      'perburuannya; kalau masih dijeda, cabut lalu bagikan ulang.';
  static const reviewExpired =
      'Belum sempat diperiksa dalam 7 hari, jadi tidak terkirim.';
  static const nameInvalid =
      'Nama ini berisi karakter yang tidak bisa dipakai.';
  static const codeInvalid = 'Kode tidak ditemukan atau sudah tidak berlaku';
  static const codeLocked = 'Terlalu banyak percobaan. Coba lagi dalam 1 jam.';
  static const offline = 'Perlu internet. Coba lagi nanti.';
  static const huntOffline = 'Perlu internet untuk menyimpan perburuan';
  static const generic = 'Belum berhasil. Coba lagi.';
  static const askParent = 'Minta Ayah atau Ibu';
  static const lostChanges = 'Sebagian perubahan tidak tersimpan';
  static const labelFlagged =
      'Nama ini tidak bisa dipakai. Hindari alamat atau nomor telepon.';

  static const checklist = [
    'Semua titik bisa dijangkau tanpa memanjat',
    'Tidak ada petunjuk di dapur, kamar mandi, tangga, kolam, atau jalan raya',
    'Pintu depan aman dilewati anak, dan ada orang dewasa di halaman',
    'Hadiah kecil sudah disembunyikan',
  ];

  static String layerName(String layerId) =>
      layerId == 'dalam' ? 'Dalam rumah' : 'Luar rumah';

  /// Reasons of the on-phone and server clue filter.
  static String filterReason(String reason) => switch (reason) {
    'PHONE' => 'sepertinya ada nomor telepon',
    'ADDRESS' => 'sepertinya ada alamat',
    'RUDE' => 'ada kata yang kurang sopan',
    'UNSAFE_PLACE' => 'menyebut tempat yang tidak aman',
    _ => 'perlu diperiksa',
  };

  /// A validator problem in words a parent can act on.
  static String problem(String code, {int? position, String? detail}) {
    final at = position == null ? '' : 'Titik $position: ';
    final thing = detail?.replaceAll('_', ' ');
    final text = switch (code) {
      'TOO_FEW_CLUES' => 'Buat minimal 2 petunjuk dan 1 harta.',
      'TOO_MANY_CLUES' => 'Petunjuknya terlalu banyak.',
      'PREMIUM_REQUIRED' => 'Perburuan gratis berisi maksimal 3 petunjuk.',
      'BAD_ORDER' => 'urutan titik perlu diperbaiki.',
      'TREASURE_NOT_LAST' => 'harta harus menjadi titik terakhir.',
      'KIND_NOT_AVAILABLE' => 'jenis petunjuk ini belum tersedia.',
      'UNKNOWN_LAYER' ||
      'OUT_OF_BOUNDS' => 'titik berada di luar peta. Pindahkan titik ini.',
      'DUPLICATE_CELL' => 'dua titik berada di tempat yang sama.',
      'UNDER_BLOCKING' =>
        'tertutup ${thing ?? 'benda besar'}: petunjuk tidak boleh di sini.',
      'UNSAFE_NEAR' =>
        'Dekat ${thing ?? 'benda berbahaya'}: petunjuk tidak boleh di sini.',
      'UNSAFE_ROOM' => 'ruangan ini tidak aman untuk petunjuk.',
      'NO_DOOR' => 'belum ada pintu antara dalam dan halaman.',
      'EMPTY_CLUE' => 'belum ada teka-teki, tulisan, atau rekaman.',
      'CHECKLIST_INCOMPLETE' => 'Centang semua dulu.',
      _ => 'perlu diperiksa.',
    };
    final sentence = '$at$text';
    return sentence[0].toUpperCase() + sentence.substring(1);
  }
}
