import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/bloc/quick_save_prompt_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// "Pengukuran tersimpan" (design MtSimpanCepat). Only the measurement copy
/// is shown now; the milestone and MPASI copy ships with those features.
Future<void> showQuickSaveSheet(
  BuildContext context, {
  required QuickSaveEvent event,
  required String childName,
  required QuickSavePromptCubit prompt,
}) async {
  if (event is! MeasurementSaved) return;
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengukuran tersimpan', style: reportText(18, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(event.summary, style: reportText(14, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              'Mau tambah foto $childName hari ini? Fotonya muncul saat titik ini diketuk di grafik.',
              style: reportText(13, color: ReportColors.muted),
            ),
            const SizedBox(height: 14),
            MomenButton('Ambil foto', icon: Icons.photo_camera_outlined, onTap: () => Navigator.pop(c, 'photo')),
            const SizedBox(height: 8),
            MomenButton('Dari galeri', primary: false, icon: Icons.photo_library_outlined, onTap: () => Navigator.pop(c, 'gallery')),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(c, 'skip'),
                child: Text('Tidak, terima kasih', style: reportText(14, color: ReportColors.muted, weight: FontWeight.w600)),
              ),
            ),
            Text(
              'Angka berat dan tinggi tidak pernah ikut di kartu bagikan kecuali Bunda memilihnya.',
              style: reportText(11, color: ReportColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
  await prompt.report(event, choice ?? 'skip');
  if (choice == null || choice == 'skip' || !context.mounted) return;
  final picker = ImagePicker();
  final x = await picker.pickImage(source: choice == 'photo' ? ImageSource.camera : ImageSource.gallery);
  if (x == null || !context.mounted) return;
  final bytes = await x.readAsBytes();
  if (!context.mounted) return;
  await openMomentEditor(
    context,
    prefill: EditorPrefill(
      tag: MomentTag.ukur,
      source: 'measurement',
      title: 'Timbang: ${event.summary}',
      date: event.measuredOn,
      measurementId: event.measurementId,
      fromGallery: choice == 'gallery',
    ),
    initialPhotos: [bytes],
  );
  if (context.mounted) momenSnack(context, 'Momen tersimpan');
}
