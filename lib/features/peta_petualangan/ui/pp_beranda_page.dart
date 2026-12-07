import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/parent_gate/server_parent_gate.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/hub_cubit.dart';
import '../data/map_store.dart';
import '../domain/hunt.dart';
import 'pp_baru_page.dart';
import 'pp_buat_hunt_page.dart';
import 'pp_gabung_page.dart';
import 'pp_gambar_page.dart';
import 'pp_main_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// The hub of Peta Petualangan (design p00).
class PpBerandaPage extends StatelessWidget {
  const PpBerandaPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => locator<HubCubit>()..load(),
    child: const _Beranda(),
  );
}

class _Beranda extends StatelessWidget {
  const _Beranda();

  /// Pushes a screen and shows what changed on the way back.
  Future<void> _open(BuildContext context, String name, Widget page) async {
    final cubit = context.read<HubCubit>();
    await ppPush(context, name, page);
    if (!cubit.isClosed) await cubit.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PpColors.page,
    appBar: ppAppBar(PpStrings.title),
    body: BlocConsumer<HubCubit, HubState>(
      listenWhen: (a, b) => b.message != null && a.message != b.message,
      listener: (context, state) => ppSnack(context, state.message!),
      builder: (context, state) {
        if (state.loading) {
          return const Center(
            child: CircularProgressIndicator(color: PpColors.primary),
          );
        }
        if (state.unknownAccount) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                PpStrings.offline,
                textAlign: TextAlign.center,
                style: ppText(15),
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: context.read<HubCubit>().refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (state.ready.isNotEmpty) ...[
                _heading('SIAP DIMAINKAN'),
                for (final h in state.ready) _ready(context, state, h),
              ],
              if (state.unfinished.isNotEmpty) ...[
                _heading('Belum selesai'),
                for (final h in state.unfinished) _unfinished(context, h),
              ],
              _heading('Peta kita'),
              if (state.maps.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Gambar petamu, sembunyikan harta karun!',
                    style: ppText(13, color: AppColors.textMedium),
                  ),
                ),
              for (final map in state.maps) _map(context, state, map),
              PpButton(
                label: 'Gambar peta baru',
                icon: Icons.add_rounded,
                onPressed: () => _open(context, 'pp-baru', const PpBaruPage()),
              ),
              if (state.sharing) ..._sharing(context, state),
              _heading('Harta yang sudah ditemukan'),
              _trophies(state),
            ],
          ),
        );
      },
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: ppText(14, weight: FontWeight.w700)),
  );

  Widget _ready(BuildContext context, HubState state, HubHunt h) {
    final hunt = h.local.hunt;
    final layers = hunt.clues.map((c) => c.layer).toSet();
    final where = layers.length > 1
        ? 'dalam & luar'
        : (layers.contains('dalam') ? 'dalam rumah' : 'halaman');
    final by = hunt.createdBy == 'child'
        ? state.family.nickname
        : state.family.parentLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PpCard(
        color: PpColors.tint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(hunt.title, style: ppText(16, weight: FontWeight.w700)),
            Text('dibuat $by · $where', style: ppText(12, color: PpColors.ink)),
            Text(_split(hunt), style: ppText(12, color: AppColors.textMedium)),
            const SizedBox(height: 12),
            PpButton(
              label: 'Mulai berburu',
              icon: Icons.play_arrow_rounded,
              onPressed: () =>
                  _open(context, 'pp-main', PpMainPage(huntId: hunt.id)),
            ),
            const SizedBox(height: 4),
            Wrap(
              children: [
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
                  onPressed: () => _open(
                    context,
                    'pp-buat-hunt',
                    PpBuatHuntPage(mapId: h.map.id, huntId: hunt.id),
                  ),
                  child: Text('Ubah', style: ppText(13)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Clue split and a rough two minutes per find.
  String _split(Hunt hunt) {
    final inside = hunt.clues.where((c) => c.layer == 'dalam').length;
    final outside = hunt.clues.length - inside;
    return [
      if (inside > 0) '$inside titik di dalam',
      if (outside > 0) '$outside titik di halaman',
      'sekitar ${hunt.clues.length * 2} menit',
    ].join(' · ');
  }

  Widget _unfinished(BuildContext context, HubHunt h) {
    final hunt = h.local.hunt;
    final moved = hunt.status == 'needs_review';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PpCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          minVerticalPadding: 12,
          title: Text(hunt.title, style: ppText(14, weight: FontWeight.w600)),
          subtitle: Text(
            moved ? 'Pindahkan titik · ${h.map.doc.name}' : h.map.doc.name,
            style: ppText(
              12,
              color: moved ? PpColors.unsafe : AppColors.textMedium,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _open(
            context,
            'pp-buat-hunt',
            PpBuatHuntPage(mapId: h.map.id, huntId: hunt.id),
          ),
        ),
      ),
    );
  }

  Widget _map(BuildContext context, HubState state, LocalMap map) {
    final drawn = map.drawnBy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PpCard(
        child: Column(
          children: [
            Semantics(
              button: true,
              label: 'Buka peta ${map.doc.name}',
              child: InkWell(
                onTap: () =>
                    _open(context, 'pp-gambar', PpGambarPage(mapId: map.id)),
                child: Row(
                  children: [
                    const Icon(
                      Icons.map_rounded,
                      size: 40,
                      color: PpColors.ink,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            map.doc.name,
                            style: ppText(15, weight: FontWeight.w700),
                          ),
                          Text(
                            'digambar bersama',
                            style: ppText(12, color: AppColors.textMedium),
                          ),
                        ],
                      ),
                    ),
                    if ((drawn['child'] ?? 0) > 0)
                      PpAvatar(
                        initial: state.family.nickname,
                        color: PpColors.child,
                      ),
                    if ((drawn['parent'] ?? 0) > 0)
                      PpAvatar(
                        initial: state.family.parentLabel,
                        color: PpColors.parent,
                      ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: PpColors.primary,
                    ),
                    icon: const Icon(Icons.flag_rounded, size: 18),
                    label: Text(
                      'Buat perburuan',
                      style: ppText(13, color: PpColors.primary),
                    ),
                    onPressed: () => _open(
                      context,
                      'pp-buat-hunt',
                      PpBuatHuntPage(mapId: map.id),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus peta ${map.doc.name}',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _delete(context, map),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, LocalMap map) async {
    final cubit = context.read<HubCubit>();
    final ask = askGate(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Hapus ${map.doc.name}?'),
        content: const Text('Peta dan perburuannya ikut terhapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await cubit.deleteMap(map, locator<ServerParentGate>(), ask);
    }
  }

  List<Widget> _sharing(BuildContext context, HubState state) => [
    _heading('Main bareng teman'),
    PpCard(
      child: Column(
        children: [
          Text(
            'Masukkan kode dari aplikasi arunika teman',
            style: ppText(13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          PpOutlineButton(
            label: 'Gabung',
            icon: Icons.group_add_rounded,
            onPressed: () => _open(context, 'pp-gabung', const PpGabungPage()),
          ),
        ],
      ),
    ),
    for (final share in state.waiting)
      ListTile(
        title: Text(share.preview.title, style: ppText(14)),
        subtitle: Text(
          share.paused
              ? PpStrings.sharedUpdating
              : share.status == 'invited'
              ? 'Kiriman dari ${share.preview.from}'
              : 'Menunggu persetujuan…',
          style: ppText(12),
        ),
        trailing: share.status == 'invited'
            ? TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(72, 44)),
                onPressed: () => context.read<HubCubit>().accept(
                  share,
                  locator<ServerParentGate>(),
                  askGate(context),
                ),
                child: const Text('Terima'),
              )
            : null,
      ),
    // Received hunts can only be played (R5.8).
    for (final hunt in state.received)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: PpCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            key: ValueKey('received-${hunt.shareId}'),
            minVerticalPadding: 12,
            title: Text(
              hunt.snapshot['title'] as String? ?? 'Harta karun',
              style: ppText(14, weight: FontWeight.w600),
            ),
            subtitle: Text(
              'dari ${hunt.snapshot['from'] ?? 'teman'}',
              style: ppText(12),
            ),
            trailing: const Icon(
              Icons.play_circle_fill_rounded,
              color: PpColors.primary,
              size: 32,
            ),
            onTap: () =>
                _open(context, 'pp-main', PpMainPage(shareId: hunt.shareId)),
          ),
        ),
      ),
  ];

  Widget _trophies(HubState state) => PpCard(
    child: state.trophies.isEmpty
        ? Text(
            'Belum ada. Yuk mulai berburu!',
            style: ppText(13, color: AppColors.textMedium),
          )
        : Column(
            children: [
              for (final t in state.trophies.take(5))
                Row(
                  children: [
                    const Icon(Icons.emoji_events_rounded, color: PpColors.ink),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t.title, style: ppText(13))),
                    Text(
                      '${t.finishedAt.toLocal().day}/${t.finishedAt.toLocal().month}',
                      style: ppText(12, color: AppColors.textMedium),
                    ),
                  ],
                ),
              Text(
                '${state.trophies.length} harta',
                style: ppText(12, color: PpColors.ink),
              ),
            ],
          ),
  );
}
