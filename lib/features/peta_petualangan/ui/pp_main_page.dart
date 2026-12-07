import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/play_cubit.dart';
import '../domain/play_machine.dart';
import '../pp_args.dart';
import '../render/layer_transition.dart';
import '../render/map_canvas.dart';
import '../render/svg_cache.dart';
import '../render/tilt_view.dart';
import 'pp_gambar_page.dart' show PpArt;
import 'pp_harta_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// The hunt itself (design p03). A child's screen: no paywall, no "salah".
class PpMainPage extends StatelessWidget {
  final String? huntId;
  final String? shareId;

  const PpMainPage({super.key, this.huntId, this.shareId});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => locator<PlayCubit>(
      param1: PlayArgs(huntId: huntId, shareId: shareId),
    )..load(),
    child: const _Main(),
  );
}

class _Main extends StatefulWidget {
  const _Main();

  @override
  State<_Main> createState() => _MainState();
}

class _MainState extends State<_Main> {
  SvgCache? _svg;

  @override
  void initState() {
    super.initState();
    // The phone is the child's now: the next parent action asks again.
    locator<ServerParentGate>().invalidate();
  }

  @override
  void dispose() {
    _svg?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<PlayCubit, PlayViewState>(
    builder: (context, state) {
      if (state.missing) {
        return PpStatusPage(
          title: 'Berburu',
          message: state.updating
              ? PpStrings.sharedUpdating
              : 'Perburuan ini belum bisa dimainkan. Minta Ayah atau Ibu memeriksanya.',
        );
      }
      if (state.loading) return const PpStatusPage(title: 'Berburu');
      if (state.result != null) {
        return PpHartaPage(
          result: state.result!,
          family: state.family,
          mapId: state.hunt!.received ? null : state.hunt!.doc.mapId,
          huntId: state.hunt!.huntId,
          onReplay: () => context.read<PlayCubit>().load(restart: true),
        );
      }
      // The treasure was just confirmed; the result follows.
      if (state.play!.phase == PlayPhase.done) {
        return const PpStatusPage(title: 'Berburu');
      }
      return _page(context, state);
    },
  );

  Widget _page(BuildContext context, PlayViewState state) {
    final cubit = context.read<PlayCubit>();
    final hunt = state.hunt!;
    if (_svg?.pack != hunt.pack) {
      _svg?.dispose();
      _svg = SvgCache(hunt.pack);
    }
    final play = state.play!;
    final confirming =
        play.phase == PlayPhase.confirm ||
        play.phase == PlayPhase.confirmTreasure;
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar(hunt.title),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: play.found / state.total,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: PpColors.found,
                    backgroundColor: Colors.white,
                    semanticsLabel: 'Kemajuan perburuan',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${play.found} dari ${state.total} ditemukan',
                          style: ppText(12, weight: FontWeight.w600),
                        ),
                      ),
                      for (final (tilted, label) in const [
                        (false, '2D Peta'),
                        (true, 'Dunia 3D'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(label, style: ppText(11)),
                            selected: state.tilted == tilted,
                            showCheckmark: false,
                            selectedColor: PpColors.tint,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => cubit.setTilted(tilted),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Text(state.layerLabel, style: ppText(13, color: PpColors.ink)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TiltView(
                  enabled: state.tilted,
                  sky: state.layerId == 'luar',
                  child: LayerTransition(
                    layerId: state.layerId,
                    // Only what was found reaches the map (R4.1).
                    child: MapCanvas(
                      doc: hunt.doc,
                      layerId: state.layerId,
                      pack: hunt.pack.components,
                      svg: _svg!,
                      found: state.foundCells,
                      avatar: state.avatar,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: play.phase == PlayPhase.move
                  ? _door(cubit, state)
                  : confirming
                  ? _confirm(cubit)
                  : _clueCard(cubit, state),
            ),
          ],
        ),
      ),
    );
  }

  Widget _door(PlayCubit cubit, PlayViewState state) {
    final where = state.layerId == 'luar'
        ? 'di luar rumah! Keluar'
        : 'di dalam rumah! Masuk';
    return Semantics(
      liveRegion: true,
      button: true,
      child: InkWell(
        key: const ValueKey('pp-door-banner'),
        onTap: () => cubit.send(PlayEvent.moveDone),
        child: PpCard(
          color: PpColors.tint,
          child: Text(
            'Petunjuk berikutnya $where lewat pintu depan bersama Ayah atau Ibu.',
            textAlign: TextAlign.center,
            style: ppText(18, weight: FontWeight.w700, color: PpColors.ink),
          ),
        ),
      ),
    );
  }

  Widget _confirm(PlayCubit cubit) => PpCard(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Ayah atau Ibu, sudah ketemu?',
          textAlign: TextAlign.center,
          style: ppText(18, weight: FontWeight.w700),
        ),
        Text(
          'Cek kertas petunjuk atau hartanya, lalu ketuk Benar.',
          textAlign: TextAlign.center,
          style: ppText(13, color: AppColors.textMedium),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PpOutlineButton(
                label: 'Belum',
                onPressed: () => cubit.send(PlayEvent.belum),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PpButton(
                label: 'Benar!',
                color: PpColors.found,
                onPressed: () => cubit.send(PlayEvent.benar),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _clueCard(PlayCubit cubit, PlayViewState state) {
    final clue = state.clue!;
    final treasure = state.play!.phase == PlayPhase.treasure;
    final anchor = clue.anchorComponent;
    return PpCard(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.42,
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text(
                treasure
                    ? 'Petunjuk terakhir: harta karun!'
                    : 'Petunjuk ${state.play!.i} dari ${state.total - 1}',
                style: ppText(13, weight: FontWeight.w700, color: PpColors.ink),
              ),
              const SizedBox(height: 8),
              Text(
                clue.text.isEmpty ? 'Dengarkan petunjuknya!' : clue.text,
                key: const ValueKey('pp-clue-body'),
                textAlign: TextAlign.center,
                style: ppText(20, weight: FontWeight.w600),
              ),
              if (state.help && anchor != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    image: true,
                    label:
                        'Gambar ${state.hunt!.pack.components[anchor]?.label ?? anchor}',
                    child: ListenableBuilder(
                      listenable: _svg!..load([anchor]),
                      builder: (_, _) => PpArt(
                        key: const ValueKey('pp-help-art'),
                        cache: _svg!,
                        id: anchor,
                        size: 160,
                      ),
                    ),
                  ),
                ),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(88, 48),
                    ),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Dengar'),
                    onPressed: cubit.listen,
                  ),
                  if (anchor != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(88, 48),
                      ),
                      icon: const Icon(Icons.image_rounded),
                      label: const Text('Bantuan gambar'),
                      onPressed: cubit.toggleHelp,
                    ),
                ],
              ),
              PpButton(
                label: treasure ? 'Buka harta!' : 'Ketemu!',
                onPressed: () => cubit.send(PlayEvent.ketemu),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
