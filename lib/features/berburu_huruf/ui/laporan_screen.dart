import 'dart:typed_data';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/features/berburu_huruf/ui/kamus_pdf.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

const _goalNames = {
  'bentuk_nama_huruf': 'Mengenal bentuk dan nama huruf',
  'bunyi_awal': 'Mengenal bunyi awal kata',
  'suku_kata': 'Mengenal suku kata',
  'susun_huruf': 'Menyusun huruf menjadi kata',
};

const _goalStatus = {
  'done': 'Tercapai',
  'progress': 'Berkembang',
  'not_started': 'Belum mulai',
};

/// "Laporan huruf", for parents; open it behind ParentalGateGuard.
class LaporanScreen extends StatefulWidget {
  final BhSession session;

  /// Hands the finished PDF to the system share sheet.
  final Future<void> Function(List<int> pdf)? sharePdf;

  const LaporanScreen({super.key, required this.session, this.sharePdf});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  late Future<BhReport> _report;

  BhSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    _report = s.repository.parentReport(s.childId);
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _setting({int? level, bool? english}) async {
    if (!s.quota.premium) return s.openPaywall(context);
    setState(() {
      s.level = level ?? s.level;
      s.english = english ?? s.english;
    });
    await s.repository.saveSettings(
      s.childId,
      level: s.level,
      english: s.english,
    );
  }

  Future<void> _export() async {
    try {
      await s.repository.authorizeExport(s.childId);
      final pdf = await buildKamusPdf(
        s.childName,
        await s.repository.kamus(s.childId),
      );
      await (widget.sharePdf ?? _share)(pdf);
    } on BhPaywallException {
      if (mounted) await s.openPaywall(context);
    } catch (e) {
      AppLogger.warning('Kamus export failed', name: 'Berburu', error: e);
      _say('Ekspor belum berhasil. Coba lagi saat online.');
    }
  }

  static Future<void> _share(List<int> pdf) => Share.shareXFiles(
    [
      XFile.fromData(
        Uint8List.fromList(pdf),
        mimeType: 'application/pdf',
        name: 'kamus-rumahku.pdf',
      ),
    ],
    fileNameOverrides: ['kamus-rumahku.pdf'],
  );

  Future<void> _deletePhotos() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus semua foto Kamus?'),
        content: const Text('Kata-katanya tetap ada. Foto tidak bisa kembali.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await s.repository.deletePhotos(s.childId);
    _say('Foto dihapus dari HP ini.');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BhReport>(
      future: _report,
      builder: (context, snap) => BhPage(
        title: 'Laporan huruf ${s.childName}',
        subtitle: snap.hasData
            ? 'Untuk Ayah Bunda · ${snap.data!.from} – ${snap.data!.to}'
            : 'Untuk Ayah Bunda',
        children: [
          if (snap.hasData)
            ..._body(snap.data!)
          else if (snap.hasError)
            const Text('Laporan butuh internet. Coba lagi nanti.')
          else
            const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 20),
          Text('Pengaturan', style: AppTextStyles.heading),
          ListTile(
            title: const Text('Level awal'),
            trailing: DropdownButton<int>(
              value: s.quota.premium ? s.level : 1,
              items: const [
                DropdownMenuItem(value: 1, child: Text('Bunyi huruf')),
                DropdownMenuItem(value: 2, child: Text('Suku kata')),
                DropdownMenuItem(value: 3, child: Text('Susun huruf')),
              ],
              onChanged: (v) => _setting(level: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Bahasa Inggris'),
            value: s.bilingual,
            onChanged: (v) => _setting(english: v),
          ),
          const ListTile(
            title: Text('Simpan foto Kamus'),
            trailing: Text('Di HP ini saja'),
          ),
          ListTile(
            title: const Text('Ekspor Kamus Rumahku (PDF)'),
            trailing: const Icon(Icons.picture_as_pdf_rounded),
            onTap: _export,
          ),
          ListTile(
            title: const Text('Hapus foto'),
            trailing: const Icon(Icons.delete_outline_rounded),
            onTap: _deletePhotos,
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BhReport r) {
    Widget total(int n, String label) => Expanded(
      child: BhCard(
        child: Column(
          children: [
            Text('$n', style: AppTextStyles.displayLarge),
            Text(label, textAlign: TextAlign.center, style: bhMuted()),
          ],
        ),
      ),
    );
    return [
      Row(
        children: [
          total(r.found, 'benda ditemukan'),
          const SizedBox(width: 8),
          total(r.lettersKnown, 'huruf dikenal'),
          const SizedBox(width: 8),
          total(r.built, 'kata disusun'),
        ],
      ),
      const SizedBox(height: 16),
      if (!r.full) ...[
        const Text(
          'Akses Premium membuka peta huruf, tujuan PAUD, dan saran minggu '
          'depan.',
        ),
        const SizedBox(height: 8),
        BhButton(
          'Lihat Akses Premium',
          onPressed: () => s.openPaywall(context),
        ),
      ] else ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final l in r.letters)
              Tooltip(
                message: l.words.join(', '),
                child: Chip(
                  label: Text(l.letter),
                  backgroundColor: switch (l.mastery) {
                    'lancar' => HurufColors.mint,
                    'belajar' => AppColors.categoryYellowBg,
                    _ => AppColors.white,
                  },
                ),
              ),
          ],
        ),
        Text(
          'Hijau: Lancar · Kuning: Sedang belajar · Putih: Belum',
          style: bhMuted(),
        ),
        for (final l in r.letters.where((l) => l.found > 0 || l.built > 0))
          ListTile(
            dense: true,
            title: Text('Huruf ${l.letter}: ${l.words.join(', ')}'),
            subtitle: Text(
              '${l.found} ditemukan · ${l.built} disusun'
              '${l.confusions.isEmpty ? '' : ' · tertukar dengan ${l.confusions.keys.join(', ')}'}',
            ),
          ),
        const SizedBox(height: 12),
        Text('Sesuai tujuan PAUD', style: AppTextStyles.heading),
        for (final g in r.goals)
          ListTile(
            dense: true,
            title: Text(_goalNames[g.key] ?? g.key),
            trailing: Text(_goalStatus[g.status] ?? g.status),
          ),
        if (r.suggestion != null) ...[
          Text('Saran minggu depan', style: AppTextStyles.heading),
          BhCard(
            child: Text(
              'Latih huruf ${r.suggestion!.letter}, sering tertukar dengan '
              '${r.suggestion!.confusedWith}. Coba cari: '
              '${r.suggestion!.words.join(', ')}.',
            ),
          ),
        ],
      ],
    ];
  }
}
