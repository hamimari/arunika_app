import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:flutter/material.dart';

/// What the child sees without Akses Premium.
///
/// It shows what Tanya Alam does, and stops there. There is no buy button in
/// front of the child: the only way on is asking a grown-up, who meets the
/// parental gate and then the existing Akses Premium screen.
class NatureLockedPreview extends StatelessWidget {
  final VoidCallback onAskGrownUp;

  const NatureLockedPreview({super.key, required this.onAskGrownUp});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.photo_camera_rounded,
                size: 72,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(height: 16),
              const Text(
                'Tanya Alam',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Foto bunga, serangga, atau burung yang kamu temukan, '
                'dan Arunika menceritakannya untukmu.',
                key: Key('nature-locked-blurb'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: AppColors.textMedium),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('nature-ask-grown-up'),
                onPressed: onAskGrownUp,
                child: const Text('Minta Ayah atau Ibu'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The terms screen, shown once before the first photo and again whenever the
/// terms change.
///
/// It is written for the grown-up, and the checkbox has to be ticked by hand:
/// accepting is not something to breeze past, because it covers photos leaving
/// the device.
class NatureTermsScreen extends StatefulWidget {
  final String termsVersion;
  final VoidCallback onAccept;
  final VoidCallback onCancel;
  final VoidCallback? onReadTerms;

  /// True when the family accepted an earlier version and the terms moved on.
  final bool reAccept;

  const NatureTermsScreen({
    super.key,
    required this.termsVersion,
    required this.onAccept,
    required this.onCancel,
    this.onReadTerms,
    this.reAccept = false,
  });

  @override
  State<NatureTermsScreen> createState() => _NatureTermsScreenState();
}

class _NatureTermsScreenState extends State<NatureTermsScreen> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: Text(widget.reAccept ? 'Syarat baru' : 'Sebelum mulai'),
        leading: IconButton(
          onPressed: widget.onCancel,
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.reAccept)
                const Text(
                  'Syarat Tanya Alam berubah. Mohon dibaca lagi ya.',
                  key: Key('nature-terms-changed'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              const SizedBox(height: 8),
              const Text(
                'Tanya Alam mengirim foto yang diambil anak ke server kami '
                'untuk dikenali, lalu foto itu dihapus. Jawaban yang didengar '
                'anak ditulis dan diperiksa tim kami.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tanya Alam bukan alat keselamatan. Tetap dampingi anak saat '
                'menjelajah, dan jangan pakai jawabannya untuk memutuskan '
                'apakah sesuatu boleh dimakan atau dipegang.',
                key: Key('nature-terms-not-safety'),
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 16),
              if (widget.onReadTerms != null)
                TextButton(
                  key: const Key('nature-read-terms'),
                  onPressed: widget.onReadTerms,
                  child: const Text('Baca syarat lengkap'),
                ),
              CheckboxListTile(
                key: const Key('nature-terms-agree'),
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Saya orang tua atau wali, dan saya setuju dengan syarat '
                  'Tanya Alam.',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('nature-terms-accept'),
                onPressed: _agreed ? widget.onAccept : null,
                child: const Text('Setuju dan mulai'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a refused photo says, in words a child can act on. The reason is the
/// one the on-device check gave; nothing was uploaded.
class NatureRefusedScreen extends StatelessWidget {
  final String reason;
  final VoidCallback onRetake;

  const NatureRefusedScreen({
    super.key,
    required this.reason,
    required this.onRetake,
  });

  static String messageFor(String reason) {
    switch (reason) {
      case RefusalReason.face:
        // Said without blaming the child, and without explaining how to get
        // around it.
        return 'Tanya Alam hanya untuk tumbuhan dan hewan ya. Coba foto '
            'bunga, daun, atau serangga di dekatmu.';
      case RefusalReason.blur:
        return 'Fotonya masih buram. Pegang pelan-pelan, lalu coba lagi.';
      case RefusalReason.dark:
        return 'Di sini agak gelap. Cari tempat yang lebih terang ya.';
      default:
        return 'Belum kelihatan tumbuhan atau hewannya. Coba lebih dekat.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.sentiment_satisfied_rounded,
                size: 64,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(height: 16),
              Text(
                messageFor(reason),
                key: const Key('nature-refused-message'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('nature-retake'),
                onPressed: onRetake,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nothing more today. It says when it comes back rather than offering a way
/// to buy more, because there is nothing to buy: the limit is part of Akses
/// Premium.
class NatureQuotaScreen extends StatelessWidget {
  final int dailyLimit;
  final VoidCallback onJournal;

  const NatureQuotaScreen({
    super.key,
    required this.dailyLimit,
    required this.onJournal,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.bedtime_rounded,
                size: 64,
                color: AppColors.mutedBlue,
              ),
              const SizedBox(height: 16),
              Text(
                'Hari ini sudah $dailyLimit foto. Besok kita jelajah lagi ya!',
                key: const Key('nature-quota-message'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('nature-open-journal'),
                onPressed: onJournal,
                child: const Text('Lihat Jurnal Alam'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Routes the cubit's stage to the screen that belongs to it, so the capture
/// screen itself only deals with the camera.
Widget natureStageScreen({
  required NatureStage stage,
  required Widget camera,
  required Widget Function() locked,
  required Widget Function() terms,
  required Widget Function() refused,
  required Widget Function() quota,
  required Widget Function() error,
}) {
  switch (stage) {
    case NatureStage.locked:
      return locked();
    case NatureStage.needsConsent:
      return terms();
    case NatureStage.refused:
      return refused();
    case NatureStage.quotaReached:
      return quota();
    case NatureStage.error:
      return error();
    case NatureStage.loading:
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    default:
      return camera;
  }
}
