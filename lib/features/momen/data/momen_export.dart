import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ExportCancelled implements Exception {
  const ExportCancelled();
}

class ExportChild {
  final String id;
  final String name;
  final DateTime birth;
  const ExportChild(this.id, this.name, this.birth);
}

class MomenExportProgress {
  bool cancelled = false;
  double value = 0;
  void check() {
    if (cancelled) throw const ExportCancelled();
  }
}

String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9 _\-]'), '').trim().replaceAll(' ', '_');

/// ZIP and PDF export of the moments stored on this phone (design Q20).
class MomenExport {
  final MomenRepository repo;
  final MomenMediaStore store;
  final Future<Directory> Function() _temp;
  final DateTime Function() _now;

  MomenExport({required this.repo, required this.store, Future<Directory> Function()? temp, DateTime Function()? now})
    : _temp = temp ?? getTemporaryDirectory,
      _now = now ?? DateTime.now;

  /// Media and `momen.json` per child and moment. Locked moments only when
  /// [includeLocked] (the caller asks for device authentication first).
  Future<File> exportZip(
    List<ExportChild> children, {
    bool includeLocked = false,
    MomenExportProgress? progress,
  }) async {
    final p = progress ?? MomenExportProgress();
    final d = _now();
    final stamp = '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    final out = File('${(await _temp()).path}/arunika-momen-$stamp.zip');
    if (out.existsSync()) await out.delete();
    final enc = ZipFileEncoder()..create(out.path);
    try {
      var total = 0;
      for (final c in children) {
        total += (await repo.moments(c.id)).length;
      }
      var done = 0;
      for (final c in children) {
        final index = <Map<String, dynamic>>[];
        for (final m in await repo.moments(c.id)) {
          p.check();
          done++;
          p.value = total == 0 ? 1 : done / total;
          final b = m.body!;
          if (b.locked && !includeLocked) continue;
          final folder = '${_safe(c.name)}/${dateOnly(m.momentDate)}_${_safe(b.title)}_${m.id.substring(0, 6)}';
          index.add({...b.toJson(), 'id': m.id, 'folder': folder});
          for (final x in await repo.media(m.id)) {
            final f = store.fileFor(x);
            if (f != null) {
              await enc.addFile(f, '$folder/${x.n}.${x.extension}');
            }
          }
        }
        final json = utf8.encode(const JsonEncoder.withIndent('  ').convert({'child': c.name, 'moments': index}));
        enc.addArchiveFile(ArchiveFile('${_safe(c.name)}/momen.json', json.length, json));
      }
    } finally {
      await enc.close();
    }
    return out;
  }

  static Uint8List _resize(Uint8List bytes) {
    final i = img.decodeImage(bytes);
    if (i == null) return bytes;
    final r = i.width >= i.height ? img.copyResize(i, width: i.width > 1080 ? 1080 : i.width) : img.copyResize(i, height: i.height > 1080 ? 1080 : i.height);
    return Uint8List.fromList(img.encodeJpg(r, quality: 80));
  }

  /// "Album PDF": one page per moment of the child's age year [ageYear]
  /// (1 = first year). Locked moments are left out.
  Future<File> exportPdf(ExportChild child, int ageYear, {MomenExportProgress? progress}) async {
    final p = progress ?? MomenExportProgress();
    final moments = [
      for (final m in await repo.moments(child.id))
        if (!m.body!.locked && MomenAge.of(child.birth, m.momentDate).months ~/ 12 + 1 == ageYear) m,
    ]..sort((a, b) => a.momentDate.compareTo(b.momentDate));
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (_) => pw.Center(
          child: pw.Text('${child.name} · tahun ke-$ageYear', style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold)),
        ),
      ),
    );
    var i = 0;
    for (final m in moments) {
      p.check();
      p.value = ++i / moments.length;
      final b = m.body!;
      final photo = (await repo.media(m.id)).where((x) => x.kind == 'photo').firstOrNull;
      final file = photo == null ? null : store.fileFor(photo);
      Uint8List? bytes;
      if (file != null) bytes = await Isolate.run(() => _resize(file.readAsBytesSync()));
      final age = MomenAge.of(child.birth, m.momentDate);
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (bytes != null)
                pw.Center(child: pw.Image(pw.MemoryImage(bytes), height: 420, fit: pw.BoxFit.contain)),
              pw.SizedBox(height: 16),
              pw.Text(b.title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.Text('${MomenAge.dateLabel(m.momentDate)} · ${age.longLabel}', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
              if (b.note.isNotEmpty) ...[pw.SizedBox(height: 10), pw.Text(b.note, style: const pw.TextStyle(fontSize: 12))],
            ],
          ),
        ),
      );
    }
    final out = File('${(await _temp()).path}/arunika-album-${_safe(child.name)}-tahun-$ageYear.pdf');
    await out.writeAsBytes(await doc.save(), flush: true);
    return out;
  }

  /// Age years that have at least one unlocked moment, for the PDF rows.
  Future<List<int>> pdfYears(ExportChild child) async {
    final years = <int>{1};
    for (final m in await repo.moments(child.id)) {
      if (!m.body!.locked) years.add(MomenAge.of(child.birth, m.momentDate).months ~/ 12 + 1);
    }
    return years.toList()..sort();
  }
}
