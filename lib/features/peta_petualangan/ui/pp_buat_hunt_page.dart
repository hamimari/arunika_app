import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/hunt_editor_cubit.dart';
import '../domain/clue.dart';
import '../pp_args.dart';
import '../render/map_canvas.dart';
import '../render/svg_cache.dart';
import 'pp_bagikan_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// Making a hunt (design p02). The server gate comes first (R3.1).
class PpBuatHuntPage extends StatelessWidget {
  final String mapId;
  final String? huntId;

  /// "Gantian": the child hides the treasure.
  final bool roleSwap;

  const PpBuatHuntPage({
    super.key,
    required this.mapId,
    this.huntId,
    this.roleSwap = false,
  });

  @override
  Widget build(BuildContext context) => PpGated(
    builder: (context) => BlocProvider(
      create: (_) => locator<HuntEditorCubit>(
        param1: HuntEditorArgs(
          mapId: mapId,
          huntId: huntId,
          roleSwap: roleSwap,
        ),
      ),
      child: const _Editor(),
    ),
  );
}

class _Editor extends StatefulWidget {
  const _Editor();

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _text = TextEditingController();
  String? _textFor;
  SvgCache? _svg;

  @override
  void initState() {
    super.initState();
    context.read<HuntEditorCubit>().load(askGate(context));
  }

  @override
  void dispose() {
    _text.dispose();
    _svg?.dispose();
    super.dispose();
  }

  Future<void> _conflict(HuntEditorCubit cubit) async {
    final useServer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        content: const Text(
          'Perburuan ini diubah di HP lain. Pakai versi terbaru?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Pakai punyaku'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Pakai terbaru'),
          ),
        ],
      ),
    );
    await cubit.resolveConflict(useServer: useServer ?? true);
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<HuntEditorCubit, HuntEditorState>(
        listenWhen: (a, b) => b.conflict != null && a.conflict == null,
        listener: (context, state) =>
            _conflict(context.read<HuntEditorCubit>()),
        builder: (context, state) {
          if (state.missing) {
            return const PpStatusPage(
              title: 'Buat perburuan',
              message: 'Perburuan tidak bisa dibuka.',
            );
          }
          if (state.loading) {
            return const PpStatusPage(title: 'Buat perburuan');
          }
          return _page(context, state);
        },
      );

  Widget _page(BuildContext context, HuntEditorState state) {
    final cubit = context.read<HuntEditorCubit>();
    final doc = state.doc!;
    final pack = state.pack!;
    if (_svg?.pack != pack) {
      _svg?.dispose();
      _svg = SvgCache(pack);
    }
    final selected = state.selectedClue;
    if (_textFor != selected?.id) {
      _textFor = selected?.id;
      _text.text = selected?.text ?? '';
    }
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar(
        'Buat perburuan',
        subtitle: 'Untuk Ayah Bunda · ${doc.name}',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (state.offline) _notice(PpStrings.huntOffline),
          if (doc.twoLayers)
            Wrap(
              spacing: 8,
              children: [
                for (final id in const ['dalam', 'luar'])
                  ChoiceChip(
                    key: ValueKey('pp-layer-$id'),
                    label: Text(PpStrings.layerName(id), style: ppText(12)),
                    selected: state.layerId == id,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => cubit.setLayer(id),
                  ),
              ],
            ),
          SizedBox(
            height: 340,
            child: MapCanvas(
              doc: doc,
              layerId: state.layerId,
              pack: pack.components,
              svg: _svg!,
              hatched: unsafeCells(
                doc,
                doc.layer(state.layerId)!,
                pack.components,
              ),
              pins: [
                for (final (i, c) in state.clues.indexed)
                  if (c.layer == state.layerId)
                    MapPin(
                      x: c.x,
                      y: c.y,
                      label: c.isTreasure ? '★' : '${i + 1}',
                      selected: state.selected == i,
                      warning:
                          c.needsMove ||
                          state.problems.any((p) => p.position == i + 1),
                    ),
              ],
              onTapCell: cubit.tapCell,
            ),
          ),
          Text(
            'Ketuk peta untuk menaruh titik. Titik terakhir menjadi harta.',
            style: ppText(12, color: AppColors.textMedium),
          ),
          if (state.message != null) _notice(state.message!),
          if (state.premiumNeeded)
            PpOutlineButton(
              label: PpStrings.askParent,
              icon: Icons.lock_rounded,
              onPressed: () {
                cubit.premiumOffered();
                openPremium(context);
              },
            ),
          if (state.ideas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Ide perburuan', style: ppText(14, weight: FontWeight.w700)),
            Wrap(
              spacing: 8,
              children: [
                for (final idea in state.ideas)
                  ActionChip(
                    avatar: idea.locked
                        ? const Icon(Icons.lock_rounded, size: 16)
                        : null,
                    label: Text(idea.name, style: ppText(12)),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onPressed: () => idea.locked
                        ? openPremium(context)
                        : cubit.applyIdeaToMap(idea),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          for (final (i, c) in state.clues.indexed) _clue(cubit, state, i, c),
          if (selected != null) _editor(context, cubit, state, selected),
          const SizedBox(height: 16),
          _checklist(context, cubit, state),
          const SizedBox(height: 12),
          for (final p in state.problems)
            if (p.code != 'CHECKLIST_INCOMPLETE')
              Text(
                PpStrings.problem(
                  p.code,
                  position: p.position,
                  detail: p.detail,
                ),
                style: ppText(12, color: PpColors.unsafe),
              ),
          const SizedBox(height: 8),
          PpButton(
            label: state.hunt!.checklist.complete && !state.checklistLocked
                ? 'Siap dimainkan'
                : 'Centang semua dulu',
            onPressed: state.canMakeReady
                ? () => cubit.makeReady(askGate(context))
                : null,
          ),
          const SizedBox(height: 8),
          PpOutlineButton(
            label: 'Simpan draf',
            onPressed: state.busy ? null : () => cubit.save(askGate(context)),
          ),
          if (state.done || state.hunt!.isReady) ...[
            const SizedBox(height: 8),
            _notice('Perburuan siap dimainkan!'),
            PpSharingButton(huntId: state.hunt!.id, label: 'Bagikan'),
          ],
        ],
      ),
    );
  }

  Widget _notice(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: PpCard(
      color: PpColors.tint,
      padding: const EdgeInsets.all(12),
      child: Text(text, style: ppText(13, color: PpColors.ink)),
    ),
  );

  Widget _clue(
    HuntEditorCubit cubit,
    HuntEditorState state,
    int i,
    Clue clue,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: state.selected == i ? PpColors.tint : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        key: ValueKey('pp-clue-${i + 1}'),
        leading: CircleAvatar(
          backgroundColor: PpColors.primary,
          foregroundColor: Colors.white,
          child: Text(clue.isTreasure ? '★' : '${i + 1}'),
        ),
        title: Text(
          state.placeOf(clue),
          style: ppText(12, weight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              clue.body.isEmpty && !clue.hasVoice
                  ? 'Belum ada petunjuk'
                  : cubit.textOf(clue),
              style: ppText(12),
            ),
            if (clue.hasVoice)
              Text(
                '🎙 0:${((clue.voiceMs ?? 0) / 1000).round().toString().padLeft(2, '0')}',
                style: ppText(12, color: PpColors.ink),
              ),
            if (clue.needsMove)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => cubit.startMove(i),
                child: Text(
                  'Pindahkan titik ini',
                  style: ppText(12, color: PpColors.unsafe),
                ),
              ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Hapus titik ${i + 1}',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => cubit.remove(i),
        ),
        onTap: () => cubit.select(i),
      ),
    ),
  );

  Widget _editor(
    BuildContext context,
    HuntEditorCubit cubit,
    HuntEditorState state,
    Clue clue,
  ) {
    final anchor = state.anchorOf(clue);
    final index = state.selected! + 1;
    return PpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Teka-teki titik $index · ${anchor?.label ?? state.placeOf(clue)}',
            style: ppText(14, weight: FontWeight.w700),
          ),
          Text(
            state.roleSwap
                ? 'Pilih teka-teki'
                : 'Pilih teka-teki atau rekam suaramu sendiri',
            style: ppText(12, color: AppColors.textMedium),
          ),
          for (final riddle in state.riddles)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                clue.riddleId == riddle.id
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: PpColors.primary,
              ),
              title: Text(riddle.text, style: ppText(13)),
              onTap: () => cubit.pickRiddle(riddle),
            ),
          TextField(
            key: const ValueKey('pp-clue-text'),
            controller: _text,
            maxLength: HuntEditorCubit.maxText,
            maxLines: 3,
            minLines: 1,
            onChanged: cubit.setText,
            decoration: const InputDecoration(
              labelText: 'Atau tulis petunjuk sendiri',
            ),
          ),
          if (cubit.textOf(clue).isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('Dengar'),
              onPressed: () => cubit.listen(clue),
            ),
          // A child's voice is never recorded.
          if (!state.roleSwap) ...[
            if (state.recording)
              PpButton(
                label:
                    'Berhenti · 0:${state.recordSeconds.toString().padLeft(2, '0')}',
                icon: Icons.stop_rounded,
                color: PpColors.unsafe,
                onPressed: cubit.stopRecording,
              )
            else
              PpOutlineButton(
                label: 'Rekam suara Ayah atau Ibu',
                icon: Icons.mic_rounded,
                onPressed: state.busy
                    ? null
                    : () => cubit.startRecording(askGate(context)),
              ),
            if (clue.hasVoice)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => cubit.deleteVoice(askGate(context)),
                child: const Text('Hapus rekaman'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _checklist(
    BuildContext context,
    HuntEditorCubit cubit,
    HuntEditorState state,
  ) => PpCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Sebelum dimainkan', style: ppText(14, weight: FontWeight.w700)),
        if (state.checklistLocked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PpOutlineButton(
              label: 'Ayah atau Ibu: periksa dulu',
              icon: Icons.family_restroom_rounded,
              onPressed: () => cubit.unlockChecklist(askGate(context)),
            ),
          ),
        for (final (i, label) in PpStrings.checklist.indexed)
          CheckboxListTile(
            key: ValueKey('pp-check-$i'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: PpColors.primary,
            value: state.hunt!.checklist.values[i],
            onChanged: state.checklistLocked ? null : (_) => cubit.tick(i),
            title: Text(label, style: ppText(13)),
          ),
      ],
    ),
  );
}
