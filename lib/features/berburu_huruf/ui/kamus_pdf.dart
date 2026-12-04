import 'dart:io';
import 'dart:typed_data';

import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:pdf/widgets.dart' as pw;

/// Kamus Rumahku as a PDF, built on the phone so photos never leave it.
Future<Uint8List> buildKamusPdf(
  String childName,
  List<BhKamusEntry> entries,
) async {
  final doc = pw.Document();
  final rows = <pw.Widget>[];
  for (final e in entries) {
    final path = e.photoPath;
    final photo = path != null && await File(path).exists()
        ? pw.MemoryImage(await File(path).readAsBytes())
        : null;
    rows.add(
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Row(
          children: [
            pw.SizedBox(
              width: 72,
              height: 72,
              child: photo == null
                  ? pw.Center(child: pw.Text(e.letter))
                  : pw.Image(photo, fit: pw.BoxFit.cover),
            ),
            pw.SizedBox(width: 12),
            pw.Text(
              '${e.letter}  ${e.word}  (${e.syllables.join('-')}'
              '${e.english.isEmpty ? '' : ', ${e.english}'})',
            ),
          ],
        ),
      ),
    );
  }
  doc.addPage(
    pw.MultiPage(
      build: (_) => [
        pw.Header(text: 'Kata-kata dari rumah $childName'),
        ...rows,
      ],
    ),
  );
  return doc.save();
}
