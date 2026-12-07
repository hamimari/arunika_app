import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/share_cubit.dart';
import '../data/pp_models.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// "Bagikan" / "Ajak teman main": nothing at all while sharing is off.
class PpSharingButton extends StatelessWidget {
  final String huntId;
  final String label;

  const PpSharingButton({super.key, required this.huntId, required this.label});

  @override
  Widget build(BuildContext context) {
    final flags = locator<FeatureFlagsNotifier>();
    return ListenableBuilder(
      listenable: flags,
      builder: (context, _) => flags.ppSharingEnabled
          ? PpOutlineButton(
              label: label,
              icon: Icons.group_rounded,
              onPressed: () =>
                  ppPush(context, 'pp-bagikan', PpBagikanPage(huntId: huntId)),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Sharing a hunt with another family (design p05), behind the gate.
class PpBagikanPage extends StatelessWidget {
  final String huntId;

  const PpBagikanPage({super.key, required this.huntId});

  @override
  Widget build(BuildContext context) => PpGated(
    builder: (context) => BlocProvider(
      create: (_) => locator<ShareCubit>(param1: huntId)..load(),
      child: const _Bagikan(),
    ),
  );
}

class _Bagikan extends StatelessWidget {
  const _Bagikan();

  @override
  Widget build(BuildContext context) => BlocBuilder<ShareCubit, ShareState>(
    builder: (context, state) {
      if (state.missing) {
        return const PpStatusPage(
          title: 'Main bareng teman',
          message: 'Perburuan tidak ditemukan.',
        );
      }
      if (state.loading) {
        return const PpStatusPage(title: 'Main bareng teman');
      }
      return _page(context, state);
    },
  );

  Widget _page(BuildContext context, ShareState state) {
    final cubit = context.read<ShareCubit>();
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: ppText(14, weight: FontWeight.w700)),
    );
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar('Main bareng teman'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            PpStrings.shareSubtitle,
            style: ppText(12, color: AppColors.textMedium),
          ),
          heading(PpStrings.sharedTitle),
          PpCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in [
                  PpStrings.sharedMap,
                  PpStrings.sharedClues(state.hunt!.clues.length),
                  if (state.hasVoice) PpStrings.sharedVoice,
                ])
                  Text(line, style: ppText(13, color: PpColors.found)),
                const SizedBox(height: 8),
                for (final line in [
                  PpStrings.neverPhoto,
                  PpStrings.neverAddress,
                  PpStrings.neverFullName,
                ])
                  Text(line, style: ppText(13, color: PpColors.unsafe)),
              ],
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: PpColors.primary,
            value: state.showNickname,
            onChanged: cubit.setShowNickname,
            title: Text(
              PpStrings.showNickname(state.family.nickname),
              style: ppText(13),
            ),
            subtitle: Text(
              PpStrings.nicknameOff,
              style: ppText(11, color: AppColors.textMedium),
            ),
          ),
          for (final warning in state.warnings)
            Text(warning, style: ppText(12, color: PpColors.unsafe)),
          if (state.warnings.isNotEmpty)
            Text(
              'Petunjuk seperti ini diperiksa tim arunika sebelum dikirim.',
              style: ppText(12, color: AppColors.textMedium),
            ),
          const SizedBox(height: 8),
          if (state.message != null)
            PpCard(
              color: PpColors.tint,
              child: Text(state.message!, style: ppText(13)),
            ),
          if (state.pendingReview)
            PpCard(
              color: PpColors.tint,
              child: Text(PpStrings.pendingReview, style: ppText(13)),
            ),
          if (state.reviewExpired)
            PpCard(
              color: PpColors.tint,
              child: Column(
                children: [
                  Text(PpStrings.reviewExpired, style: ppText(13)),
                  const SizedBox(height: 8),
                  PpOutlineButton(
                    label: 'Bagikan lagi',
                    onPressed: state.busy
                        ? null
                        : () => cubit.create(askGate(context)),
                  ),
                ],
              ),
            ),
          heading(PpStrings.codeTitle),
          PpCard(
            child: Column(
              children: [
                if (state.code != null)
                  Text(
                    state.code!.split('').join(' '),
                    key: const ValueKey('pp-share-code'),
                    semanticsLabel: 'Kode ${state.code!.split('').join(' ')}',
                    style: ppText(28, weight: FontWeight.w700),
                  ),
                Text(
                  PpStrings.codeHelp,
                  textAlign: TextAlign.center,
                  style: ppText(12, color: AppColors.textMedium),
                ),
                const SizedBox(height: 12),
                if (state.active != null)
                  PpOutlineButton(
                    label: 'Buat kode baru',
                    onPressed: state.busy
                        ? null
                        : () =>
                              cubit.newCode(state.active!.id, askGate(context)),
                  )
                else if (!state.pendingReview)
                  PpButton(
                    label: 'Buat kode',
                    onPressed: state.busy
                        ? null
                        : () => cubit.create(askGate(context)),
                  ),
              ],
            ),
          ),
          if (state.links.isNotEmpty) ...[
            heading('Atau kirim ke teman arunika'),
            for (final link in state.links)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(link.label, style: ppText(13)),
                leading: IconButton(
                  tooltip: 'Hapus teman ${link.label}',
                  icon: const Icon(Icons.person_remove_rounded),
                  onPressed: () => cubit.removeLink(link, askGate(context)),
                ),
                trailing: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(72, 44)),
                  onPressed: state.busy
                      ? null
                      : () => cubit.send(link, askGate(context)),
                  child: const Text('Kirim'),
                ),
              ),
          ],
          if (state.shares.isNotEmpty) heading('Sedang dibagikan'),
          for (final share in state.shares) _share(context, cubit, share),
          const SizedBox(height: 12),
          Text(
            PpStrings.accessEnds,
            style: ppText(12, color: AppColors.textMedium),
          ),
        ],
      ),
    );
  }

  Widget _share(
    BuildContext context,
    ShareCubit cubit,
    PpShareOwner share,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: PpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            share.status == 'active' ? 'Aktif' : PpStrings.pendingReview,
            style: ppText(13, weight: FontWeight.w700),
          ),
          if (share.paused)
            Text(PpStrings.sharePaused, style: ppText(12, color: PpColors.ink)),
          for (final member in share.members)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${member.label} · ${switch (member.status) {
                      'requested' => 'minta izin',
                      'invited' => 'diundang',
                      'approved' => 'dimainkan ${member.plays}x',
                      'declined' => 'tidak disetujui',
                      _ => 'keluar',
                    }}',
                    style: ppText(12),
                  ),
                ),
                if (member.status == 'requested') ...[
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 44),
                    ),
                    onPressed: () => cubit.decide(
                      share.id,
                      member.id,
                      approve: false,
                      ask: askGate(context),
                    ),
                    child: const Text('Tolak'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 44),
                    ),
                    onPressed: () => cubit.decide(
                      share.id,
                      member.id,
                      approve: true,
                      ask: askGate(context),
                    ),
                    child: const Text('Setujui'),
                  ),
                ],
              ],
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: () => cubit.revoke(share.id, askGate(context)),
              child: Text('Cabut', style: ppText(13, color: PpColors.unsafe)),
            ),
          ),
        ],
      ),
    ),
  );
}
