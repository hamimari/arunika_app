import 'dart:typed_data';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/ui/kamus_pdf.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

/// The parent's Berburu Huruf settings, on the Huruf report.
class HurufSettingsSection extends StatefulWidget {
  final BhRepository repository;
  final String childId;
  final String childName;
  final bool premium;

  /// Hands the finished PDF to the system share sheet.
  final Future<void> Function(List<int> pdf)? sharePdf;
  final void Function(BuildContext context)? openPremium;

  const HurufSettingsSection({
    super.key,
    required this.repository,
    required this.childId,
    required this.childName,
    required this.premium,
    this.sharePdf,
    this.openPremium,
  });

  @override
  State<HurufSettingsSection> createState() => _HurufSettingsSectionState();
}

class _HurufSettingsSectionState extends State<HurufSettingsSection> {
  int _level = 1;
  bool _english = true;

  @override
  void initState() {
    super.initState();
    widget.repository.settings(widget.childId).then((s) {
      if (!mounted) return;
      setState(() {
        _level = s.level;
        _english = s.english;
      });
    });
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _premium() => widget.openPremium != null
      ? widget.openPremium!(context)
      : context.push('/premium');

  Future<void> _setting({int? level, bool? english}) async {
    if (!widget.premium) return _premium();
    setState(() {
      _level = level ?? _level;
      _english = english ?? _english;
    });
    await widget.repository.saveSettings(
      widget.childId,
      level: _level,
      english: _english,
    );
  }

  Future<void> _export() async {
    try {
      await widget.repository.authorizeExport(widget.childId);
      final pdf = await buildKamusPdf(
        widget.childName,
        await widget.repository.kamus(widget.childId),
      );
      await (widget.sharePdf ?? _share)(pdf);
    } on BhPaywallException {
      if (mounted) _premium();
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
    await widget.repository.deletePhotos(widget.childId);
    _say('Foto dihapus dari HP ini.');
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pengaturan', style: AppTextStyles.heading),
        ListTile(
          title: const Text('Level awal'),
          trailing: DropdownButton<int>(
            value: widget.premium ? _level : 1,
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
          value: widget.premium && _english,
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
          title: const Text(
            'Hapus foto',
            style: TextStyle(color: ReportColors.danger),
          ),
          trailing: const Icon(
            Icons.delete_outline_rounded,
            color: ReportColors.danger,
          ),
          onTap: _deletePhotos,
        ),
      ],
    ),
  );
}
