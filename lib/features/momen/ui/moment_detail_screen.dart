import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/drive/drive_backup.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/share_card_screen.dart';
import 'package:arunika_app/features/momen/ui/voice_note.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/core/growth/growth_format.dart';
import 'package:arunika_app/data/models/response/growth_response.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:arunika_app/features/report/ui/tumbuh_screen.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:local_auth/local_auth.dart';

/// Opens a moment; a locked one asks for the phone's own lock first.
Future<void> openMomentDetail(BuildContext context, Moment moment) async {
  if (moment.body?.locked ?? false) {
    final ok = await authenticateForMoment();
    if (!ok || !context.mounted) return;
  }
  await pushMomen(context, MomentDetailScreen(momentId: moment.id));
}

Future<bool> authenticateForMoment({LocalAuthentication? auth}) async {
  try {
    return await (auth ?? LocalAuthentication()).authenticate(localizedReason: 'Buka momen terkunci');
  } catch (_) {
    return false;
  }
}

/// The nearest measurement within 15 days of [date], if any.
GrowthMeasurement? nearestMeasurement(List<GrowthMeasurement> all, DateTime date, {int maxDays = 15}) {
  GrowthMeasurement? best;
  var bestGap = maxDays + 1;
  for (final m in all) {
    final gap = MomenAge.day(m.measuredOn).difference(MomenAge.day(date)).inDays.abs();
    if (gap < bestGap) {
      best = m;
      bestGap = gap;
    }
  }
  return best;
}

String measurementSummary(GrowthMeasurement m) => [
  if (m.weightKg != null) '${formatDecimal(m.weightKg!)} kg',
  if (m.heightCm != null) '${m.heightCm!.toStringAsFixed(m.heightCm! % 1 == 0 ? 0 : 1).replaceAll('.', ',')} cm',
].join(' · ');

class MomentDetailScreen extends StatefulWidget {
  final String momentId;
  const MomentDetailScreen({super.key, required this.momentId});

  @override
  State<MomentDetailScreen> createState() => _MomentDetailScreenState();
}

class _MomentDetailScreenState extends State<MomentDetailScreen> {
  final repo = locator<MomenRepository>();
  final store = locator<MomenMediaStore>();
  Moment? _moment;
  List<MomentMedia> _media = [];
  MomenChild? _child;
  final _page = PageController();
  final _downloading = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await repo.moment(widget.momentId);
    final media = m == null ? <MomentMedia>[] : await repo.media(m.id);
    final c = await MomenChild.first();
    if (!mounted) return;
    setState(() {
      _moment = m;
      _media = media;
      _child = c;
    });
    for (final x in media) {
      if (x.kind == 'photo' && store.fileFor(x) == null && x.driveFileId != null) _download(m!, x);
    }
  }

  Future<void> _download(Moment m, MomentMedia x) async {
    setState(() => _downloading.add(x.n));
    final got = await locator<DriveBackup>().fetchMedia(m, x);
    if (!mounted) return;
    setState(() {
      _downloading.remove(x.n);
      if (got != null) _media = [for (final y in _media) y.n == x.n ? got : y];
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = _moment;
    final child = _child;
    if (m == null || m.body == null || child == null) {
      return const MomenPage(title: 'Momen', child: Center(child: CircularProgressIndicator()));
    }
    final b = m.body!;
    final name = child.name;
    final age = MomenAge.of(child.birth, b.momentDate);
    final photos = _media.where((x) => x.kind == 'photo').toList();
    final video = _media.where((x) => x.kind == 'video').firstOrNull;
    final voice = _media.where((x) => x.kind == 'voice').firstOrNull;
    final growth = context.read<GrowthCubit?>();
    final near = growth == null ? null : nearestMeasurement(growth.state.measurements, b.momentDate);
    final by = [
      'Ditulis ${b.authorLabel.display}',
      if (b.editedByLabel != null) 'diubah ${b.editedByLabel!.display}',
      if (b.visibleToChild) 'boleh dilihat $name nanti',
    ].join(' · ');
    final other = b.authorLabel.other.display;
    return MomenPage(
      title: 'Momen',
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photos.isNotEmpty)
            SizedBox(
              height: 300,
              child: PageView(
                controller: _page,
                children: [
                  for (final p in photos)
                    () {
                      final f = store.fileFor(p);
                      if (f != null) return Image.file(f, fit: BoxFit.cover);
                      return Container(
                        color: MomenColors.photoBg,
                        alignment: Alignment.center,
                        child: _downloading.contains(p.n)
                            ? const CircularProgressIndicator()
                            : Text('Foto ada di HP $other', style: reportText(13, color: MomenColors.photoInk)),
                      );
                    }(),
                ],
              ),
            )
          else if (video != null)
            Container(
              height: 200,
              color: MomenColors.photoBg,
              alignment: Alignment.center,
              child: const Icon(Icons.play_circle_outline, size: 56, color: MomenColors.photoInk),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [TagChip(b.tag), if (b.locked) ...[const SizedBox(width: 8), const Icon(Icons.lock_outline, size: 16)]]),
                const SizedBox(height: 8),
                Text('${MomenAge.dateLabel(b.momentDate)} · ${age.longLabel}', style: reportText(12, color: ReportColors.muted)),
                const SizedBox(height: 4),
                Text(b.title, style: reportText(20, weight: FontWeight.w700)),
                if (b.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(b.note, style: reportText(14, color: ReportColors.tipText)),
                ],
                if (voice != null && store.fileFor(voice) != null) ...[
                  const SizedBox(height: 12),
                  VoicePlayer(file: store.fileFor(voice)!, durationMs: voice.durationMs ?? 0),
                ],
                ..._fields(b),
                if (near != null) ...[
                  const SizedBox(height: 12),
                  ReportCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(measurementSummary(near), style: reportText(16, weight: FontWeight.w700)),
                              Text('Pengukuran terdekat, ${MomenAge.dayMonth(near.measuredOn)}', style: reportText(12, color: ReportColors.muted)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                            MainShell.shellKey.currentState?.openTumbuh(segment: TumbuhSegment.growth);
                          },
                          child: Text('Grafik', style: reportText(14, color: ReportColors.link, weight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(by, style: reportText(12, color: ReportColors.muted)),
                const SizedBox(height: 16),
                if (!b.locked) ...[
                  MomenButton('Bagikan kartu', icon: Icons.ios_share, onTap: () => pushMomen(context, ShareCardScreen.forMoment(m, child, _media))),
                  const SizedBox(height: 8),
                ],
                MomenButton('Ubah', primary: false, onTap: () async {
                  final saved = await openMomentEditor(context, existing: m);
                  if (saved) _load();
                }),
                const SizedBox(height: 8),
                MomenButton('Hapus', primary: false, color: ReportColors.danger, onTap: () => _delete(m)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _fields(MomentBody b) {
    final rows = <(String, String)>[
      if (b.milestoneLabel != null) ('Milestone', b.milestoneLabel!),
      if (b.eventName != null && b.eventName!.isNotEmpty) ('Acara', b.eventName!),
      if (b.food != null && b.food!.isNotEmpty)
        ('Makanan pertama', '${b.food}${b.reaction == null ? '' : ' · ${switch (b.reaction!) {
          Reaction.suka => 'Suka',
          Reaction.biasa => 'Biasa',
          Reaction.menolak => 'Menolak',
        }}'}'),
    ];
    return [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ReportCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.$1, style: reportText(12, color: ReportColors.muted)),
                Text(r.$2, style: reportText(15, weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
    ];
  }

  Future<void> _delete(Moment m) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Hapus momen ini?', style: reportText(18, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                'Menghapus momen juga menghapus fotonya dari HP ini dan dari cadangan Google Drive keluarga.',
                textAlign: TextAlign.center,
                style: reportText(13, color: ReportColors.muted),
              ),
              const SizedBox(height: 14),
              MomenButton('Hapus', color: ReportColors.danger, onTap: () => Navigator.pop(c, true)),
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    await repo.delete(m.id);
    if (mounted) Navigator.of(context).pop();
  }
}
