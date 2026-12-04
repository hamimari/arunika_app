import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:flutter/material.dart';

/// "Akses Premium" shown inside a hunt. Prices and the purchase stay on the
/// app's `/premium` screen (store billing, behind the parental gate); this
/// sheet only explains and sends the parent there.
Future<bool> showBhPaywall(
  BuildContext context, {
  required String childName,
  bool quotaUsed = true,
}) async {
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Akses Premium', style: AppTextStyles.displayLarge),
            Text(
              quotaUsed
                  ? '$childName sudah menemukan 1 benda hari ini!'
                  : 'Buka semua level untuk $childName',
            ),
            const Text('Lanjutkan berburu huruf tanpa batas'),
            const SizedBox(height: 10),
            for (final benefit in const [
              'Berburu tanpa batas setiap hari',
              'Level suku kata dan susun huruf',
              'Dua bahasa: Indonesia dan Inggris',
              'Ekspor Kamus Rumahku (PDF)',
              'Laporan huruf lengkap untuk orang tua',
            ])
              Text('✓ $benefit'),
            const SizedBox(height: 16),
            BhButton(
              'Lihat paket langganan',
              onPressed: () => Navigator.of(context).pop(true),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Nanti saja'),
            ),
            Text(
              'Satu langganan untuk semua fitur Arunika. Huruf dasar A–Z '
              'tetap gratis.',
              style: bhMuted(),
            ),
          ],
        ),
      ),
    ),
  );
  return go ?? false;
}
