import 'dart:io';

import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/drive_connect_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_export.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/sync/momen_sync.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/recovery_code_screen.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

DriveConnectCubit buildDriveConnectCubit() => DriveConnectCubit(
  repo: locator<MomenRepository>(),
  api: locator<MomenApi>(),
  auth: locator<DriveAuth>(),
  drive: locator<DriveBackup>(),
  keyring: locator<MomenKeyring>(),
  crypto: locator<MomenCrypto>(),
  sync: locator<MomenSyncController>(),
  events: locator<MomenEventQueue>(),
);

/// "Penyimpanan Momen" (design MtPenyimpanan).
class MomenStorageScreen extends StatelessWidget {
  final DriveConnectCubit? cubit;
  const MomenStorageScreen({super.key, this.cubit});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => (cubit ?? buildDriveConnectCubit())..load(),
    child: const _StorageBody(),
  );
}

class _StorageBody extends StatelessWidget {
  const _StorageBody();

  Future<void> _consentAndConnect(BuildContext context) async {
    final cubit = context.read<DriveConnectCubit>();
    final owner = cubit.state.devices.where((d) => d.id == cubit.state.myDeviceId).firstOrNull?.authorLabel.display ?? 'Bunda';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sambungkan Google Drive'),
        content: Text('Foto disimpan di Google Drive milik $owner sendiri, bukan di server arunika.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Lanjut')),
        ],
      ),
    );
    if (ok == true) await cubit.connect();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<DriveConnectCubit, StorageState>(
    listenWhen: (a, b) => a.message != b.message && b.message != null,
    listener: (context, s) => momenSnack(context, s.message!),
    builder: (context, s) {
      final cubit = context.read<DriveConnectCubit>();
      if (!s.loaded) return const MomenPage(title: 'Penyimpanan Momen', child: Center(child: CircularProgressIndicator()));
      final me = s.devices.where((d) => d.id == s.myDeviceId).firstOrNull;
      final mine = me?.authorLabel.display ?? 'Bunda';
      final other = me?.authorLabel.other.display ?? 'Ayah';
      return MomenPage(
        title: 'Penyimpanan Momen',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Di HP ini', style: reportText(12, color: ReportColors.muted)),
                  Text(formatBytes(s.bytes), style: reportText(22, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  for (final c in s.children) Text('${c.name} · ${c.moments} momen', style: reportText(13)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (!s.driveConnected) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: MomenColors.warnBg, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Foto hanya ada di HP ini', style: reportText(15, color: MomenColors.warnInk, weight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Kalau HP hilang atau rusak, foto momen ikut hilang. $other juga belum bisa melihat foto dari HP $mine.',
                      style: reportText(13, color: MomenColors.warnInk),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              MomenButton('Sambungkan Google Drive', icon: Icons.cloud_upload_outlined, onTap: s.busy ? null : () => _consentAndConnect(context)),
              const SizedBox(height: 6),
              Text('Foto disimpan di Google Drive milik $mine sendiri, bukan di server arunika.', style: reportText(12, color: ReportColors.muted)),
            ] else ...[
              ReportCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Google Drive keluarga', style: reportText(15, weight: FontWeight.w700)),
                    Text(
                      '${s.email ?? ''} · terakhir ${s.lastBackup == null ? 'belum ada' : relativeAgo(s.lastBackup!)}',
                      style: reportText(12, color: ReportColors.muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DriveBackup.crossAccountRead
                          ? 'Folder arunika · Momen keluarga dibagikan ke $other. Momen yang $other simpan ikut muncul di HP $mine, begitu juga sebaliknya.'
                          : 'Setiap HP mencadangkan fotonya sendiri.',
                      style: reportText(12, color: ReportColors.tipText),
                    ),
                  ],
                ),
              ),
              if (!s.hasKeyBackup) ...[
                const SizedBox(height: 8),
                MomenButton('Buat PIN Momen', primary: false, icon: Icons.pin_outlined, onTap: () => _createPin(context)),
              ],
              const SizedBox(height: 8),
              MomenButton('Putuskan Google Drive', primary: false, color: ReportColors.danger, onTap: cubit.disconnect),
            ],
            const MomenLabel('HP DI MOMEN'),
            for (final d in s.devices.where((d) => d.status != 'revoked'))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: const Color(0xFFF3E3D3), child: Text(d.authorLabel.display[0], style: reportText(14, weight: FontWeight.w700))),
                title: Text('${d.authorLabel.display}${d.id == s.myDeviceId ? ' (HP ini)' : ''}', style: reportText(14, weight: FontWeight.w600)),
                subtitle: Text(_deviceStatus(d, d.id == s.myDeviceId ? s.pendingUploads : d.pendingUploads), style: reportText(12, color: ReportColors.muted)),
                trailing: d.id == s.myDeviceId
                    ? null
                    : TextButton(
                        onPressed: () => _removeDevice(context, d),
                        child: Text('Hapus HP', style: reportText(13, color: ReportColors.danger, weight: FontWeight.w600)),
                      ),
              ),
            MomenSwitchRow(title: 'Cadangkan hanya lewat Wi-Fi', value: s.wifiOnly, onChanged: cubit.setWifiOnly),
            const MomenLabel('PENGATURAN MOMEN'),
            for (final c in s.children) ...[
              Text(c.name, style: reportText(14, weight: FontWeight.w700)),
              MomenSwitchRow(title: 'Pengingat foto bulanan', value: c.settings.remindersOn, onChanged: (v) => cubit.setSettings(c.id, remindersOn: v)),
              MomenSwitchRow(title: 'Cek sebelum dibagikan ke publik', value: c.settings.publicCheckOn, onChanged: (v) => cubit.setSettings(c.id, publicCheckOn: v)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Acara yang disembunyikan', style: reportText(14, weight: FontWeight.w600)),
                subtitle: Text(c.settings.hiddenEvents.isEmpty ? 'Tidak ada' : '${c.settings.hiddenEvents.length} acara', style: reportText(12, color: ReportColors.muted)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _hiddenEvents(context, c),
              ),
            ],
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Row(
                children: [
                  Text('Kode pemulihan', style: reportText(14, weight: FontWeight.w600)),
                  if (!s.recoveryConfirmed) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: MomenColors.warnBg, borderRadius: BorderRadius.circular(999)),
                      child: Text('Belum disimpan', style: reportText(11, color: MomenColors.warnInk, weight: FontWeight.w700)),
                    ),
                  ],
                ],
              ),
              subtitle: Text('Tampilkan kode baru', style: reportText(12, color: ReportColors.link)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _newCode(context),
            ),
            const MomenLabel('UNDUH'),
            ..._downloads(context, s),
            const SizedBox(height: 10),
            ReportCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text('Album Keluarga di arunika', style: reportText(14, weight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text('Segera', style: reportText(12, color: MomenColors.warnInk, weight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 4),
                  Text('Simpan dan bagikan foto ke $other tanpa Google Drive, terenkripsi sehingga tim arunika pun tidak bisa melihatnya.', style: reportText(12, color: ReportColors.tipText)),
                  const SizedBox(height: 8),
                  MomenButton(s.kabari ? 'Kami akan kabari' : 'Kabari saya', primary: false, onTap: s.kabari ? null : cubit.kabari),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'arunika tidak pernah melihat foto momen. Catatan dan tanggal momen disinkronkan lewat akun keluarga dalam bentuk terenkripsi, supaya tetap ada saat ganti HP.',
              style: reportText(11, color: ReportColors.muted),
            ),
          ],
        ),
      );
    },
  );

  String _deviceStatus(MomenDeviceInfo d, int pending) {
    if (d.pending) return 'Menunggu izin';
    final err = d.lastError;
    if (err != null) {
      return switch (err) {
        'drive_auth' => 'Google Drive perlu disambungkan lagi',
        'drive_quota' => 'Penyimpanan Google Drive penuh',
        'network' => 'Tidak ada koneksi',
        _ => 'Ada masalah sinkron',
      };
    }
    if (pending > 0) return '$pending foto menunggu Wi-Fi';
    return 'Tersinkron';
  }

  List<Widget> _downloads(BuildContext context, StorageState s) {
    if (s.children.isEmpty) return const [];
    final child = s.children.first;
    return [
      _DownloadRow(
        label: 'Semua foto dan catatan (ZIP) · ${formatBytes(s.bytes)}',
        run: (progress) async {
          final ex = locator<MomenExport>();
          var includeLocked = false;
          if (await _hasLocked()) includeLocked = await authenticateForMoment();
          final f = await ex.exportZip(
            [for (final c in s.children) ExportChild(c.id, c.name, await _birth(c.id))],
            includeLocked: includeLocked,
            progress: progress,
          );
          await locator<MomenEventQueue>().add('export', {'kind': 'zip'});
          await _shareAndDelete(f, 'application/zip');
        },
      ),
      FutureBuilder<List<int>>(
        future: () async {
          final ex = locator<MomenExport>();
          return ex.pdfYears(ExportChild(child.id, child.name, await _birth(child.id)));
        }(),
        builder: (context, snap) => Column(
          children: [
            for (final y in snap.data ?? const [1])
              _DownloadRow(
                label: y == 1 ? 'Album PDF tahun pertama ${child.name}' : 'Album PDF tahun ke-$y ${child.name}',
                run: (progress) async {
                  final f = await locator<MomenExport>().exportPdf(ExportChild(child.id, child.name, await _birth(child.id)), y, progress: progress);
                  await locator<MomenEventQueue>().add('export', {'kind': 'pdf'});
                  await _shareAndDelete(f, 'application/pdf');
                },
              ),
          ],
        ),
      ),
    ];
  }

  Future<DateTime> _birth(String childId) => MomenChild.birthOf(childId);

  Future<bool> _hasLocked() async {
    final repo = locator<MomenRepository>();
    for (final e in (await repo.countByChild()).keys) {
      if ((await repo.moments(e)).any((m) => m.body?.locked ?? false)) return true;
    }
    return false;
  }

  Future<void> _shareAndDelete(File f, String mime) async {
    try {
      await Share.shareXFiles([XFile(f.path, mimeType: mime)]);
    } finally {
      if (f.existsSync()) await f.delete();
    }
  }

  Future<void> _createPin(BuildContext context) async {
    final c = TextEditingController();
    final cubit = context.read<DriveConnectCubit>();
    final pin = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Buat PIN Momen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('6 angka. Dipakai bersama Google Drive untuk memulihkan catatan kalau semua HP hilang.'),
            TextField(controller: c, keyboardType: TextInputType.number, obscureText: true, maxLength: 6),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Simpan')),
        ],
      ),
    );
    if (pin != null && RegExp(r'^\d{6}$').hasMatch(pin)) {
      await cubit.createPin(pin);
    } else if (pin != null && context.mounted) {
      momenSnack(context, 'PIN Momen harus 6 angka');
    }
  }

  Future<void> _removeDevice(BuildContext context, MomenDeviceInfo d) async {
    final cubit = context.read<DriveConnectCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Hapus HP ${d.authorLabel.display}?'),
        content: const Text('HP itu tidak bisa lagi membuka Momen sampai diizinkan ulang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) await cubit.removeDevice(d.id);
  }

  Future<void> _newCode(BuildContext context) async {
    final cubit = context.read<DriveConnectCubit>();
    final words = await cubit.newRecoveryCode();
    if (words.isEmpty || !context.mounted) return;
    await pushMomen(
      context,
      RecoveryCodeScreen(
        words: words,
        standalone: true,
        onDone: (confirmed) async {
          if (confirmed) await cubit.confirmRecoverySaved();
          if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
        },
      ),
    );
  }

  Future<void> _hiddenEvents(BuildContext context, StorageChild c) async {
    final cubit = context.read<DriveConnectCubit>();
    final content = await locator<MomenContentRepository>().load();
    if (!context.mounted) return;
    final hidden = {...c.settings.hiddenEvents};
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(padding: EdgeInsets.all(16), child: Text('Acara yang disembunyikan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              for (final e in content.events)
                CheckboxListTile(
                  value: hidden.contains(e.key),
                  title: Text(e.name),
                  onChanged: (v) => set(() => v == true ? hidden.add(e.key) : hidden.remove(e.key)),
                ),
              Padding(padding: const EdgeInsets.all(16), child: MomenButton('Simpan', onTap: () => Navigator.pop(ctx, hidden))),
            ],
          ),
        ),
      ),
    );
    if (result != null) await cubit.setSettings(c.id, hiddenEvents: result.toList());
  }
}

class _DownloadRow extends StatefulWidget {
  final String label;
  final Future<void> Function(MomenExportProgress) run;
  const _DownloadRow({required this.label, required this.run});

  @override
  State<_DownloadRow> createState() => _DownloadRowState();
}

class _DownloadRowState extends State<_DownloadRow> {
  MomenExportProgress? _progress;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.download_outlined),
    title: Text(widget.label, style: reportText(14, weight: FontWeight.w600)),
    subtitle: _progress == null ? null : const LinearProgressIndicator(),
    trailing: _progress == null ? null : TextButton(onPressed: () => _progress!.cancelled = true, child: const Text('Batal')),
    onTap: _progress != null
        ? null
        : () async {
            final p = MomenExportProgress();
            final messenger = ScaffoldMessenger.of(context);
            setState(() => _progress = p);
            try {
              await widget.run(p);
            } on ExportCancelled {
              // Cancelled by the parent.
            } catch (_) {
              messenger.showSnackBar(const SnackBar(content: Text('Belum bisa membuat unduhan. Coba lagi.')));
            } finally {
              if (mounted) setState(() => _progress = null);
            }
          },
  );
}
