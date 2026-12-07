import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/join_cubit.dart';
import 'pp_main_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// Joining a friend's hunt with their code (design p06), behind the gate.
class PpGabungPage extends StatelessWidget {
  const PpGabungPage({super.key});

  @override
  Widget build(BuildContext context) => PpGated(
    builder: (context) => BlocProvider(
      create: (_) => locator<JoinCubit>()..load(),
      child: const _Gabung(),
    ),
  );
}

class _Gabung extends StatelessWidget {
  const _Gabung();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PpColors.page,
    appBar: ppAppBar('Gabung main bareng'),
    body: BlocBuilder<JoinCubit, JoinState>(
      builder: (context, state) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (state.message != null) ...[
            PpCard(
              color: PpColors.tint,
              child: Text(
                state.message!,
                textAlign: TextAlign.center,
                style: ppText(13),
              ),
            ),
            const SizedBox(height: 12),
          ],
          ...switch (state.phase) {
            JoinPhase.code => _code(context, state),
            JoinPhase.preview => _preview(context, state),
            JoinPhase.waiting => _waiting(context),
            JoinPhase.approved => _approved(context, state),
            JoinPhase.declined => [
              Text(
                'Belum disetujui. Tanyakan lagi ke orang tua teman, ya.',
                textAlign: TextAlign.center,
                style: ppText(15),
              ),
            ],
          },
        ],
      ),
    ),
  );

  List<Widget> _code(BuildContext context, JoinState state) {
    final cubit = context.read<JoinCubit>();
    Widget key(String label, VoidCallback onTap, {Widget? child}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              key: ValueKey('pp-key-$label'),
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: SizedBox(
                height: 52,
                child: Center(
                  child: child ?? Text(label, style: ppText(20)),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return [
      Text(
        'Masukkan kode dari aplikasi arunika teman',
        textAlign: TextAlign.center,
        style: ppText(14),
      ),
      const SizedBox(height: 12),
      Semantics(
        label: 'Kode ${state.digits.split('').join(' ')}',
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 6; i++)
              Container(
                key: ValueKey('pp-code-box-$i'),
                width: 44,
                height: 52,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PpColors.primary),
                ),
                child: Text(
                  i < state.digits.length ? state.digits[i] : '',
                  style: ppText(22, weight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final row in const [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9],
      ])
        Row(
          children: [for (final d in row) key('$d', () => cubit.digit(d))],
        ),
      Row(
        children: [
          const Expanded(child: SizedBox()),
          key('0', () => cubit.digit(0)),
          key(
            'Hapus',
            cubit.backspace,
            child: const Icon(Icons.backspace_outlined),
          ),
        ],
      ),
      const SizedBox(height: 12),
      PpButton(
        label: 'Gabung',
        onPressed: state.digits.length == 6 && !state.busy
            ? () => cubit.lookup(askGate(context))
            : null,
      ),
    ];
  }

  List<Widget> _preview(BuildContext context, JoinState state) {
    final cubit = context.read<JoinCubit>();
    final preview = state.preview!;
    return [
      PpCard(
        color: PpColors.tint,
        child: Column(
          children: [
            Text(preview.title, style: ppText(17, weight: FontWeight.w700)),
            Text(
              'dari ${preview.from} · ${preview.mapName} · ${preview.clueCount} petunjuk',
              textAlign: TextAlign.center,
              style: ppText(12, color: PpColors.ink),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        PpStrings.joinNote(preview.from),
        textAlign: TextAlign.center,
        style: ppText(12, color: AppColors.textMedium),
      ),
      const SizedBox(height: 12),
      TextFormField(
        key: const ValueKey('pp-family-label'),
        initialValue: state.familyLabel,
        maxLength: 30,
        onChanged: cubit.setLabel,
        decoration: const InputDecoration(labelText: 'Nama keluargamu'),
      ),
      const SizedBox(height: 8),
      PpButton(
        label: 'Minta izin ke orang tua ${preview.from}',
        onPressed: state.busy ? null : () => cubit.join(askGate(context)),
      ),
    ];
  }

  List<Widget> _waiting(BuildContext context) => [
    const Center(child: CircularProgressIndicator(color: PpColors.primary)),
    const SizedBox(height: 16),
    Text(
      'Menunggu persetujuan…',
      textAlign: TextAlign.center,
      style: ppText(16, weight: FontWeight.w700),
    ),
    const SizedBox(height: 12),
    PpOutlineButton(
      label: 'Periksa lagi',
      onPressed: context.read<JoinCubit>().check,
    ),
  ];

  List<Widget> _approved(BuildContext context, JoinState state) => [
    Text(
      'Disetujui! Perburuannya sudah ada di HP ini.',
      textAlign: TextAlign.center,
      style: ppText(16, weight: FontWeight.w700),
    ),
    const SizedBox(height: 16),
    PpButton(
      label: 'Mulai berburu',
      onPressed: () => Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'pp-main'),
          builder: (_) => PpMainPage(shareId: state.shareId),
        ),
      ),
    ),
  ];
}
