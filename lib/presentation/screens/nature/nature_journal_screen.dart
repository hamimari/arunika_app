import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/presentation/screens/nature/nature_journal_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_safety_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The Indonesian name of each group, for the filter row and the tiles.
const Map<String, String> natureGroupNames = {
  'flower': 'Bunga',
  'tree': 'Pohon',
  'plant': 'Tanaman',
  'insect': 'Serangga',
  'bird': 'Burung',
  'mammal': 'Mamalia',
  'reptile': 'Reptil',
  'amphibian': 'Amfibi',
  'fish': 'Ikan',
  'spider': 'Laba-laba',
  'mushroom': 'Jamur',
  'pet': 'Peliharaan',
  'farm': 'Ternak',
};

/// Jurnal Alam: everything the child has found, their level, their badges and
/// this week's missions.
class NatureJournalScreen extends StatefulWidget {
  final VoidCallback onCapture;

  const NatureJournalScreen({super.key, required this.onCapture});

  @override
  State<NatureJournalScreen> createState() => _NatureJournalScreenState();
}

class _NatureJournalScreenState extends State<NatureJournalScreen> {
  @override
  void initState() {
    super.initState();
    context.read<NatureJournalCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NatureJournalCubit>();
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(title: const Text('Jurnal Alam')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('journal-capture'),
        onPressed: widget.onCapture,
        icon: const Icon(Icons.camera_alt_rounded),
        label: const Text('Foto'),
      ),
      body: BlocBuilder<NatureJournalCubit, JournalState>(
        builder: (context, state) {
          if (state.status == JournalStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.status == JournalStatus.error) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Jurnalnya belum bisa dibuka.',
                    key: Key('journal-error'),
                  ),
                  TextButton(
                    onPressed: cubit.load,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _LevelCard(journal: state.journal),
                if (state.pendingCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      '${state.pendingCount} temuan menunggu internet.',
                      key: const Key('journal-pending'),
                      style: const TextStyle(color: AppColors.textMedium),
                    ),
                  ),
                if (state.journal.missions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Misi minggu ini',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  for (final mission in state.journal.missions)
                    _MissionTile(
                      mission: mission,
                      onClaim: () => cubit.claimMission(mission.id),
                    ),
                ],
                if (state.journal.badges.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Lencana',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final badge in state.journal.badges)
                        _BadgeChip(badge: badge),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (state.groups.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final group in state.groups)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              key: Key('journal-filter-$group'),
                              label: Text(natureGroupNames[group] ?? group),
                              selected: state.groupFilter == group,
                              onSelected: (_) => cubit.filterByGroup(group),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                if (state.status == JournalStatus.empty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      'Belum ada temuan. Ayo foto sesuatu di luar!',
                      key: Key('journal-empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                for (final entry in state.visible) _EntryTile(entry: entry),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  final NatureJournal journal;

  const _LevelCard({required this.journal});

  @override
  Widget build(BuildContext context) {
    final toGo = journal.nextLevelAt - journal.found;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.categoryGreenBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.categoryGreen,
            child: Text(
              '${journal.level}',
              key: const Key('journal-level'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${journal.found} temuan',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (toGo > 0)
                  Text(
                    '$toGo lagi untuk naik level',
                    key: const Key('journal-next-level'),
                    style: const TextStyle(color: AppColors.textMedium),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionTile extends StatelessWidget {
  final NatureMission mission;
  final VoidCallback onClaim;

  const _MissionTile({required this.mission, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('mission-${mission.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(mission.title),
      subtitle: LinearProgressIndicator(
        value: mission.target == 0
            ? 0
            : (mission.progress / mission.target).clamp(0, 1).toDouble(),
      ),
      trailing: mission.claimable
          ? FilledButton(
              key: Key('mission-claim-${mission.id}'),
              onPressed: onClaim,
              child: const Text('Ambil'),
            )
          : Text('${mission.progress}/${mission.target}'),
    );
  }
}

/// A badge the child has earned. The journal only lists earned ones, so there
/// is nothing here to lock or fade.
class _BadgeChip extends StatelessWidget {
  final NatureBadge badge;

  const _BadgeChip({required this.badge});

  @override
  Widget build(BuildContext context) {
    return Chip(
      key: Key('badge-${badge.code}'),
      avatar: const Icon(Icons.emoji_events_rounded, size: 18),
      label: Text(badge.title),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final NatureJournalEntry entry;

  const _EntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key('entry-${entry.speciesId}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: NatureSafetyColors.background(entry.safetyLevel),
          child: Icon(
            NatureSafetyColors.icon(entry.safetyLevel),
            color: NatureSafetyColors.border(entry.safetyLevel),
          ),
        ),
        title: Text(entry.name),
        subtitle: Text(
          [
            natureGroupNames[entry.group] ?? entry.group,
            if (entry.timesFound > 1) '${entry.timesFound}×',
            if (entry.placeLabel.isNotEmpty) entry.placeLabel,
          ].join(' • '),
        ),
        trailing: entry.pendingSync
            ? const Icon(
                Icons.cloud_upload_outlined,
                key: Key('entry-pending-icon'),
                color: AppColors.textLight,
              )
            : entry.hasCard
            ? const Icon(
                Icons.style_rounded,
                key: Key('entry-card-icon'),
                color: AppColors.ctaRust,
              )
            : null,
      ),
    );
  }
}
