import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart'
    show GrowthCubit;
import 'package:arunika_app/presentation/screens/nature/nature_capture_screen.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_journal_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_journal_screen.dart';
import 'package:arunika_app/services/nature/nature_vision.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Wires Tanya Alam for the signed-in parent's child.
///
/// Both screens need a child id — the quota, the journal and the age the facts
/// are written for all belong to one child — so the id is resolved once here,
/// and until it is known the screen waits rather than calling with a guess.
class NatureEntryPage extends StatefulWidget {
  /// Opens the journal instead of the camera.
  final bool journal;

  const NatureEntryPage({super.key, this.journal = false});

  @override
  State<NatureEntryPage> createState() => _NatureEntryPageState();
}

class _NatureEntryPageState extends State<NatureEntryPage> {
  late final Future<String?> _childId = GrowthCubit.firstChildId();
  NatureVision? _vision;

  @override
  void dispose() {
    _vision?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _childId,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final childId = snapshot.data;
        if (childId == null) {
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Tambahkan profil anak dulu ya, supaya temuannya tersimpan.',
                  key: Key('nature-no-child'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        final repository = locator<NatureRepository>();
        if (widget.journal) {
          return BlocProvider(
            create: (_) =>
                NatureJournalCubit(repository: repository, childId: childId),
            child: NatureJournalScreen(
              onCapture: () => context.push('/tanya-alam'),
            ),
          );
        }
        final vision = _vision ??= MlKitNatureVision();
        return BlocProvider(
          create: (_) => NatureCubit(
            repository: repository,
            childId: childId,
            largestFaceArea: vision.largestFaceArea,
            labelPhoto: vision.labels,
          ),
          child: NatureCaptureScreen(
            onAskGrownUp: () => context.push('/premium', extra: true),
            onOpenJournal: () => context.push('/jurnal-alam'),
            onReadTerms: () => context.push('/terms'),
          ),
        );
      },
    );
  }
}
