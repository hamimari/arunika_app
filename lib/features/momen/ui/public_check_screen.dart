import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';

/// "Cek dulu sebelum ke publik" (design MtBagikanPublik). Pops true on
/// "Lanjut, buka menu bagikan".
class PublicCheckScreen extends StatefulWidget {
  final String targetLabel;
  const PublicCheckScreen({super.key, this.targetLabel = 'Instagram / TikTok'});

  @override
  State<PublicCheckScreen> createState() => _PublicCheckScreenState();
}

class _PublicCheckScreenState extends State<PublicCheckScreen> {
  static const items = [
    'Tidak ada seragam sekolah, papan nama, atau alamat yang terlihat',
    'Tidak ada anak lain yang bisa dikenali',
    'Bunda nyaman kalau foto ini dilihat orang yang tidak dikenal',
  ];
  final _ticked = <int>{};

  @override
  Widget build(BuildContext context) => MomenPage(
    title: 'Cek dulu sebelum ke publik',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kartu ini akan bisa dilihat orang yang tidak dikenal di ${widget.targetLabel}.',
          style: reportText(14, color: ReportColors.tipText),
        ),
        const SizedBox(height: 12),
        ReportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final t in const [
                'Nama lengkap dan tanggal lahir tidak pernah ikut',
                'Lokasi foto sudah dihapus',
                'Berat dan tinggi hanya ikut kalau dinyalakan',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle, size: 18, color: MomenColors.ok),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t, style: reportText(13))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const MomenLabel('Pastikan juga foto ini:'),
        for (var i = 0; i < items.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: MomenColors.brand,
            value: _ticked.contains(i),
            onChanged: (v) => setState(() => v == true ? _ticked.add(i) : _ticked.remove(i)),
            title: Text(items[i], style: reportText(14)),
          ),
        const SizedBox(height: 12),
        MomenButton(
          'Lanjut, buka menu bagikan',
          onTap: _ticked.length == items.length ? () => Navigator.of(context).pop(true) : null,
        ),
        const SizedBox(height: 10),
        Text(
          'Cek ini muncul tiap kali berbagi ke publik. Bisa dimatikan di Penyimpanan dan pengaturan Momen.',
          style: reportText(11, color: ReportColors.muted),
        ),
      ],
    ),
  );
}
