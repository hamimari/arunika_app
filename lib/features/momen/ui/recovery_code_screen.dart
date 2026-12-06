import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// "Simpan kode pemulihan": the 24 words, shown once.
class RecoveryCodeScreen extends StatefulWidget {
  final List<String> words;

  /// Called with whether "Sudah saya simpan" was ticked.
  final ValueChanged<bool> onDone;
  final bool standalone;

  const RecoveryCodeScreen({
    super.key,
    required this.words,
    required this.onDone,
    this.standalone = false,
  });

  @override
  State<RecoveryCodeScreen> createState() => _RecoveryCodeScreenState();
}

class _RecoveryCodeScreenState extends State<RecoveryCodeScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Simpan kode pemulihan', style: reportText(20, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          'Kode ini satu-satunya cara membuka catatan Momen kalau semua HP hilang. arunika tidak bisa membacanya dan tidak bisa mengirim ulang. Tulis di kertas atau simpan di tempat aman.',
          style: reportText(13, color: ReportColors.muted),
        ),
        const SizedBox(height: 14),
        ReportCard(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < widget.words.length; i++)
                Container(
                  width: 96,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(color: ReportColors.segmentBg, borderRadius: BorderRadius.circular(10)),
                  child: Text('${i + 1}. ${widget.words[i]}', style: reportText(12, weight: FontWeight.w600)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        MomenButton(
          'Salin',
          primary: false,
          icon: Icons.copy,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: widget.words.join(' ')));
            if (context.mounted) momenSnack(context, 'Kode disalin');
          },
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: MomenColors.brand,
          value: _saved,
          onChanged: (v) => setState(() => _saved = v ?? false),
          title: Text('Sudah saya simpan di tempat aman', style: reportText(14, weight: FontWeight.w600)),
        ),
        const SizedBox(height: 8),
        MomenButton('Lanjut', onTap: _saved ? () => widget.onDone(true) : null),
        TextButton(
          onPressed: () => widget.onDone(false),
          child: Text('Nanti saja', style: reportText(13, color: ReportColors.muted)),
        ),
      ],
    );
    if (!widget.standalone) {
      return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), child: body);
    }
    return MomenPage(title: 'Kode pemulihan', child: body);
  }
}
