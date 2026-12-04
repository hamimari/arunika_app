import 'package:arunika_app/features/berburu_huruf/bloc/check_bloc.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/result_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Camera, checking and verdict of one hunt, driven by [CheckBloc].
class CameraScreen extends StatelessWidget {
  final BhSession session;
  final BhHunt hunt;

  const CameraScreen({super.key, required this.session, required this.hunt});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CheckBloc(
        repository: session.repository,
        recognizer: session.recognizer,
        pack: session.pack,
        hunt: hunt,
        childId: session.childId,
      ),
      child: BlocBuilder<CheckBloc, CheckState>(
        builder: (context, state) => switch (state.status) {
          CheckStatus.aiming => _aiming(context),
          CheckStatus.checkingLocal || CheckStatus.checkingServer => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    state.status == CheckStatus.checkingServer
                        ? 'Sebentar, dilihat lebih teliti…'
                        : 'Melihat bendanya…',
                  ),
                ],
              ),
            ),
          ),
          _ => ResultView(session: session, hunt: hunt, state: state),
        },
      ),
    );
  }

  Widget _aiming(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Tutup',
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              Chip(
                label: Text(
                  '${hunt.letter}  Cari: ${hunt.syllable ?? hunt.letter}-',
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
          const Text(
            'Taruh bendanya di dalam kotak',
            style: TextStyle(color: Colors.white),
          ),
          Expanded(
            child: session.viewfinder(
              (path) => context.read<CheckBloc>().add(PhotoTaken(path)),
            ),
          ),
        ],
      ),
    ),
  );
}
