import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/recover_screen.dart';
import 'package:arunika_app/features/momen/ui/recovery_code_screen.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Shown inside Tumbuh › Momen until this phone is set up.
class MomenSetupScreen extends StatelessWidget {
  const MomenSetupScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<MomenSetupCubit, MomenSetupState>(
    builder: (context, s) {
      switch (s.step) {
        case MomenSetupStep.loading:
        case MomenSetupStep.ready:
          return const Center(child: CircularProgressIndicator());
        case MomenSetupStep.needsAuthor:
          return _Card(
            icon: Icons.phone_android,
            title: 'Siapa yang memakai HP ini?',
            body:
                'Nama ini tampil di momen yang ditulis dari HP ini, misalnya "Ditulis Bunda". Tidak bisa diubah, kecuali HP ini dihapus dari Momen.',
            children: [
              for (final l in AuthorLabel.values) ...[
                MomenButton(
                  l.display,
                  primary: l == AuthorLabel.bunda,
                  onTap: () => context.read<MomenSetupCubit>().chooseAuthor(l),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        case MomenSetupStep.showRecovery:
          return RecoveryCodeScreen(
            words: s.recoveryWords,
            onDone: (confirmed) => confirmed
                ? context.read<MomenSetupCubit>().confirmRecoverySaved()
                : context.read<MomenSetupCubit>().leaveRecoveryUnconfirmed(),
          );
        case MomenSetupStep.waitingApproval:
          return _Card(
            icon: Icons.hourglass_top,
            title: 'Minta izin dari HP lain',
            body:
                'Buka Momen di HP ${s.author?.other.display ?? 'lain'} lalu ketuk "Izinkan". Halaman ini terbuka sendiri setelah diizinkan.',
            children: [
              MomenButton(
                'Saya punya kode pemulihan',
                primary: false,
                onTap: () => Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider.value(
                      value: context.read<MomenSetupCubit>(),
                      child: const RecoverScreen(),
                    ),
                  ),
                ),
              ),
            ],
          );
        case MomenSetupStep.failed:
          return _Card(
            icon: Icons.cloud_off,
            title: 'Momen belum bisa dibuka',
            body: s.message ?? 'Coba lagi sebentar lagi.',
            children: [MomenButton('Coba lagi', onTap: () => context.read<MomenSetupCubit>().init())],
          );
      }
    },
  );
}

class _Card extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final List<Widget> children;

  const _Card({required this.icon, required this.title, required this.body, required this.children});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
    child: ReportCard(
      radius: 24,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: const Color(0xFFFDEBDD), borderRadius: BorderRadius.circular(24)),
            child: Icon(icon, size: 36, color: MomenColors.brand),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: reportText(18, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: reportText(13, color: ReportColors.muted)),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    ),
  );
}
