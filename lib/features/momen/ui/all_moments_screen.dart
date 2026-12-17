import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_timeline_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/letters_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_storage_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/monthly_photo_screen.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Semua momen: the full list, a sub-page of Momen (PRD R1.4).
class AllMomentsScreen extends StatelessWidget {
  const AllMomentsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ReportColors.page,
    appBar: AppBar(
      backgroundColor: ReportColors.page,
      elevation: 0,
      title: Text(
        'Semua momen',
        style: reportText(18, weight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Semua momen ${context.select<MomentTimelineCubit, String>((c) => c.state.childName)} berurutan, termasuk yang tanpa foto. Untuk melihatnya di peta, kembali ke Momen.',
              style: reportText(12, color: ReportColors.muted),
            ),
          ),
          const Expanded(child: AllMomentsList()),
        ],
      ),
    ),
  );
}

/// Every moment in order, with the filters (design MtLinimasa, now Semua momen).
class AllMomentsList extends StatelessWidget {
  const AllMomentsList({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<MomentTimelineCubit, TimelineState>(
        builder: (context, s) {
          if (!s.loaded)
            return const Center(child: CircularProgressIndicator());
          final child = s.child;
          if (child == null) return const SizedBox.shrink();
          final cubit = context.read<MomentTimelineCubit>();
          return RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                if (s.isEmpty)
                  ..._empty(context, s)
                else
                  ..._full(context, s, cubit),
              ],
            ),
          );
        },
      );

  List<Widget> _empty(BuildContext context, TimelineState s) {
    final name = s.childName;
    return [
      ReportCard(
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: const Color(0xFFFDEBDD),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.photo_camera_outlined,
                size: 44,
                color: MomenColors.brand,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Simpan momen pertama $name',
              style: reportText(18, weight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Foto dan catatan kecil hari ini akan jadi cerita yang $name suka lihat nanti. Momen tersusun otomatis menurut usia.',
              textAlign: TextAlign.center,
              style: reportText(13, color: ReportColors.muted),
            ),
            const SizedBox(height: 14),
            MomenButton(
              'Tambah momen',
              icon: Icons.add,
              onTap: () => openMomentEditor(context),
            ),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                style: reportText(12, color: ReportColors.muted),
                children: [
                  const TextSpan(text: 'Punya foto lama? '),
                  WidgetSpan(
                    child: GestureDetector(
                      onTap: () => openMomentEditor(context),
                      child: Text(
                        'Tambahkan dari galeri',
                        style: reportText(
                          12,
                          color: ReportColors.link,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const TextSpan(text: ', tanggalnya ikut terbaca.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'IDE MOMEN USIA ${s.ageHeading.toUpperCase()}',
        style: reportText(
          13,
          color: ReportColors.muted,
          weight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.7,
        children: [
          for (final i in s.ideas)
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => openMomentEditor(
                context,
                prefill: EditorPrefill(
                  tag: i.tag,
                  title: i.text,
                  milestoneLabel: i.milestoneLabel,
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: ReportColors.shadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TagChip(i.tag),
                    const SizedBox(height: 6),
                    Text(
                      i.text,
                      style: reportText(13, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _full(
    BuildContext context,
    TimelineState s,
    MomentTimelineCubit cubit,
  ) {
    final name = s.childName;
    final store = locator<MomenMediaStore>();
    return [
      if (s.monthlyN != null) ...[
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () =>
              pushMomen(context, MonthlyPhotoScreen(monthN: s.monthlyN!)),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFDEBDD),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: MomenColors.brand,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${s.monthlyN}',
                        style: reportText(
                          22,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'BULAN',
                        style: reportText(
                          10,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$name genap ${s.monthlyN} bulan hari ini!',
                        style: reportText(15, weight: FontWeight.w700),
                      ),
                      Text(
                        'Ambil foto bulanan dengan pose yang sama seperti bulan lalu.',
                        style: reportText(12, color: const Color(0xFF7A3A0E)),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Color(0xFF9A4410)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      Row(
        children: [
          Expanded(
            child: MomenButton(
              'Tambah momen',
              icon: Icons.add,
              onTap: () => openMomentEditor(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MomenButton(
              'Surat untuk $name',
              primary: false,
              icon: Icons.mail_outline,
              color: MomenColors.letter,
              onTap: () => pushMomen(context, const LettersScreen()),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final f in const [
              (TimelineFilter.all, 'Semua'),
              (TimelineFilter.milestone, 'Milestone'),
              (TimelineFilter.bulanan, 'Bulanan'),
              (TimelineFilter.tradisi, 'Tradisi'),
              (TimelineFilter.ukur, 'Pengukuran'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f.$2),
                  selected: s.filter == f.$1,
                  showCheckmark: false,
                  selectedColor: ReportColors.ink,
                  backgroundColor: Colors.white,
                  labelStyle: reportText(
                    13,
                    color: s.filter == f.$1
                        ? Colors.white
                        : ReportColors.tipText,
                    weight: FontWeight.w600,
                  ),
                  onSelected: (_) => cubit.setFilter(f.$1),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final g in s.shownGroups) ...[
        _GroupHeader(g),
        for (final e in g.entries)
          _Entry(entry: e, child: s.child!, store: store),
      ],
      if (s.hiddenGroups.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(left: 36),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: cubit.expandAll,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ReportColors.segmentBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Lihat bulan ke-${s.hiddenFromNumber} sampai lahir · ${s.hiddenMoments} momen',
                style: reportText(
                  13,
                  color: ReportColors.tipText,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 14),
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => pushMomen(context, const MomenStorageScreen()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(
                s.driveConnected
                    ? Icons.cloud_done_outlined
                    : Icons.phone_android,
                size: 20,
                color: s.driveConnected ? MomenColors.ok : ReportColors.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.driveConnected
                      ? 'Foto tersimpan di HP ini. Dicadangkan ke Google Drive keluarga ${s.lastBackup == null ? 'belum lama ini' : relativeAgo(s.lastBackup!)}.'
                      : 'Foto hanya ada di HP ini.',
                  style: reportText(12, color: ReportColors.tipText),
                ),
              ),
              if (!s.driveConnected)
                Text(
                  'Sambungkan Google Drive',
                  style: reportText(
                    12,
                    color: ReportColors.link,
                    weight: FontWeight.w600,
                  ),
                ),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: ReportColors.muted,
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _GroupHeader extends StatelessWidget {
  final TimelineGroup group;
  const _GroupHeader(this.group);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
    child: Row(
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: ReportColors.ink,
            shape: BoxShape.circle,
          ),
          child: Text(
            '${group.number}',
            style: reportText(11, color: Colors.white, weight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(group.title, style: reportText(15, weight: FontWeight.w700)),
              Text(
                group.subtitle,
                style: reportText(12, color: ReportColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Entry extends StatelessWidget {
  final TimelineEntry entry;
  final MomenChild child;
  final MomenMediaStore store;

  const _Entry({required this.entry, required this.child, required this.store});

  @override
  Widget build(BuildContext context) {
    final m = entry.moment;
    final b = m.body!;
    final age = MomenAge.of(child.birth, m.momentDate);
    final photo = entry.media.where((x) => x.kind == 'photo').firstOrNull;
    final video = entry.media.where((x) => x.kind == 'video').firstOrNull;
    final hasFile = photo != null && store.thumbFor(photo) != null;
    String label = '';
    if (!b.locked && photo != null && !hasFile)
      label = 'Foto ada di HP ${b.authorLabel.display}';
    final showTile =
        photo != null || video != null || b.locked && b.media.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Center(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: MomenColors.tag(b.tag).ink,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => openMomentDetail(context, m),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: ReportColors.shadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showTile)
                      MomenPhotoTile(
                        file: photo == null ? null : store.thumbFor(photo),
                        locked: b.locked,
                        video: video != null && photo == null,
                        label: b.locked ? 'Foto terkunci' : label,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TagChip(b.tag),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${MomenAge.dayMonth(m.momentDate)} · ${age.shortLabel}',
                                  style: reportText(
                                    11,
                                    color: ReportColors.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            b.title,
                            style: reportText(14, weight: FontWeight.w700),
                          ),
                          if (b.note.isNotEmpty && !b.locked)
                            Text(
                              b.note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: reportText(
                                12,
                                color: ReportColors.tipText,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              'Ditulis ${b.authorLabel.display}',
                              if (b.tag == MomentTag.ukur) 'dari Pertumbuhan',
                            ].join(' · '),
                            style: reportText(11, color: ReportColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
