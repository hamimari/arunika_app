import 'dart:math';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/map_editor_cubit.dart';
import '../domain/component.dart';
import '../domain/map_doc.dart';
import '../render/layer_transition.dart';
import '../render/map_canvas.dart';
import '../render/svg_cache.dart';
import 'pp_buat_hunt_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

const _tabNames = {
  'stiker': 'Stiker',
  'gambar': 'Gambar',
  'jalur': 'Jalur',
  'penanda': 'Penanda',
  'perabot': 'Perabot',
  'mainan': 'Mainan',
  'ruangan': 'Ruangan',
};

/// Drawing the map together (design p01).
class PpGambarPage extends StatelessWidget {
  final String mapId;

  const PpGambarPage({super.key, required this.mapId});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => locator<MapEditorCubit>(param1: mapId)..load(),
    child: const _Gambar(),
  );
}

class _Gambar extends StatefulWidget {
  const _Gambar();

  @override
  State<_Gambar> createState() => _GambarState();
}

class _GambarState extends State<_Gambar> {
  SvgCache? _svg;

  @override
  void dispose() {
    _svg?.dispose();
    super.dispose();
  }

  SvgCache _cache(MapEditorState state) {
    if (_svg?.pack != state.pack) {
      _svg?.dispose();
      _svg = SvgCache(state.pack!);
    }
    return _svg!;
  }

  Future<String?> _askName(String title, [String initial = '']) =>
      showDialog<String>(
        context: context,
        builder: (_) => _NameDialog(title: title, initial: initial),
      );

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<MapEditorCubit, MapEditorState>(
        listenWhen: (a, b) => a.toastId != b.toastId,
        listener: (context, state) => ppSnack(context, state.toast!),
        builder: (context, state) {
          if (state.missing) {
            return const PpStatusPage(
              title: 'Peta',
              message: 'Peta ini sudah tidak ada.',
            );
          }
          if (state.loading) return const PpStatusPage(title: 'Peta');
          return _page(context, state);
        },
      );

  Widget _page(BuildContext context, MapEditorState state) {
    final cubit = context.read<MapEditorCubit>();
    final doc = state.doc!;
    final layer = state.layer!;
    final placingPath = state.pack!.components[state.component]?.isPath == true;
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar(
        doc.name,
        subtitle: switch (state.save) {
          SaveState.saving => 'Menyimpan…',
          SaveState.offline => 'Tersimpan di HP ini',
          SaveState.saved => 'Tersimpan',
        },
        actions: [
          IconButton(
            tooltip: 'Urungkan',
            icon: const Icon(Icons.undo_rounded),
            onPressed: state.canUndo ? cubit.undo : null,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _switches(cubit, state),
            if (state.prompt != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  state.prompt!,
                  key: const ValueKey('pp-prompt'),
                  textAlign: TextAlign.center,
                  style: ppText(13, color: PpColors.ink),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: LayerTransition(
                  layerId: state.layerId,
                  origin: _doorAlignment(doc, state.layerId),
                  child: MapCanvas(
                    doc: doc,
                    layerId: state.layerId,
                    pack: state.pack!.components,
                    svg: _cache(state),
                    hatched: unsafeCells(doc, layer, state.pack!.components),
                    highlightItem: state.selected ?? state.highlight,
                    drawing: placingPath || state.colouring,
                    onDrawn: (points) => cubit.drawn([
                      for (final o in points) Point(o.dx, o.dy),
                    ]),
                    onTapCell: cubit.tapCell,
                    onMoveStart: cubit.dragStart,
                    onMoveItem: (item, x, y) => cubit.moveItem(item.id, x, y),
                    onMoveEnd: cubit.dragEnd,
                    onTapRoom: state.component != null
                        ? null
                        : (room) async {
                            final name = await _askName(
                              'Nama ruangan',
                              room.name,
                            );
                            if (name != null) cubit.renameRoom(room.id, name);
                          },
                    onEnter:
                        doc.layer('dalam') != null && state.layerId == 'luar'
                        ? (_) => cubit.enter()
                        : null,
                  ),
                ),
              ),
            ),
            if (state.selectedItem != null) _selection(cubit, state),
            _tools(context, cubit, state),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: PpButton(
                label: 'Selesai menggambar? Buat perburuan →',
                onPressed: () => ppPush(
                  context,
                  'pp-buat-hunt',
                  PpBuatHuntPage(mapId: doc.mapId),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Alignment _doorAlignment(MapDoc doc, String layerId) {
    for (final door in doc.doors) {
      final end = door.endOn(layerId);
      if (end != null) {
        return Alignment(
          2 * (end.x + 0.5) / doc.cols - 1,
          2 * (end.y + 0.5) / doc.rows - 1,
        );
      }
    }
    return Alignment.center;
  }

  Widget _switches(MapEditorCubit cubit, MapEditorState state) {
    final doc = state.doc!;
    Widget chip(
      String label,
      bool selected,
      VoidCallback onTap, {
      Color color = PpColors.primary,
      Key? key,
    }) => ChoiceChip(
      key: key,
      label: Text(
        label,
        style: ppText(
          12,
          weight: FontWeight.w600,
          color: selected ? Colors.white : AppColors.textDark,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: color,
      backgroundColor: Colors.white,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (_) => onTap(),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Wrap(
        spacing: 8,
        alignment: WrapAlignment.center,
        children: [
          if (doc.twoLayers)
            for (final id in const ['luar', 'dalam'])
              chip(
                '${PpStrings.layerName(id)} ${doc.layer(id)?.items.length ?? 0}',
                state.layerId == id,
                () => cubit.setLayer(id),
                color: PpColors.ink,
                key: ValueKey('pp-layer-$id'),
              )
          else
            ActionChip(
              label: Text(
                doc.layer('luar') == null
                    ? 'Tambah halaman'
                    : 'Tambah dalam rumah',
                style: ppText(12),
              ),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onPressed: cubit.addLayer,
            ),
          chip(
            state.family.nickname,
            state.turn == 'child',
            () => cubit.setTurn('child'),
            color: PpColors.child,
            key: const ValueKey('pp-turn-child'),
          ),
          chip(
            state.family.parentLabel,
            state.turn == 'parent',
            () => cubit.setTurn('parent'),
            color: PpColors.parent,
            key: const ValueKey('pp-turn-parent'),
          ),
        ],
      ),
    );
  }

  Widget _selection(MapEditorCubit cubit, MapEditorState state) {
    final item = state.selectedItem!;
    final child = item.by == 'child';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          PpAvatar(
            initial: child ? state.family.nickname : state.family.parentLabel,
            color: child ? PpColors.child : PpColors.parent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              state.pack!.components[item.c]?.label ?? item.c,
              style: ppText(13, weight: FontWeight.w600),
            ),
          ),
          if (state.canRotate)
            IconButton(
              tooltip: 'Putar',
              icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
              onPressed: cubit.rotate,
            ),
          IconButton(
            tooltip: 'Hapus',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: cubit.deleteSelected,
          ),
        ],
      ),
    );
  }

  Widget _tools(
    BuildContext context,
    MapEditorCubit cubit,
    MapEditorState state,
  ) {
    final offered = state.pack!.offered(state.tab, state.layerId);
    return Column(
      children: [
        Row(
          children: [
            for (final tab in state.tabs)
              Expanded(
                child: TextButton(
                  key: ValueKey('pp-tab-$tab'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => cubit.setTab(tab),
                  child: Text(
                    _tabNames[tab]!,
                    style: ppText(
                      13,
                      weight: state.tab == tab
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: state.tab == tab
                          ? PpColors.primary
                          : AppColors.textMedium,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Mewarnai',
              isSelected: state.colouring,
              color: state.colouring ? PpColors.primary : null,
              icon: const Icon(Icons.brush_rounded),
              onPressed: cubit.toggleColouring,
            ),
          ],
        ),
        SizedBox(
          height: 76,
          child: state.colouring
              ? _palette(cubit, state)
              : ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    if (state.tab == 'penanda' || state.tab == 'ruangan')
                      _tile(
                        key: const ValueKey('pp-add-label'),
                        label: state.layerId == 'dalam'
                            ? 'Nama ruangan'
                            : 'Nama tempat',
                        selected: false,
                        art: const Icon(Icons.text_fields_rounded),
                        onTap: () async {
                          final name = await _askName('Nama tempat');
                          if (name != null) cubit.addLabel(name);
                        },
                      ),
                    for (final c in offered) _component(cubit, state, c),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _component(
    MapEditorCubit cubit,
    MapEditorState state,
    ComponentMeta c,
  ) {
    final cache = _cache(state);
    cache.load([c.id]);
    return _tile(
      key: ValueKey('pp-component-${c.id}'),
      label: c.label,
      selected: state.component == c.id,
      art: _Art(cache: cache, id: c.id),
      onTap: () => cubit.pick(c.id),
    );
  }

  Widget _tile({
    required Key key,
    required String label,
    required bool selected,
    required Widget art,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 68,
          decoration: BoxDecoration(
            color: selected ? PpColors.tint : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? PpColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 36, height: 36, child: Center(child: art)),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ppText(10),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _palette(MapEditorCubit cubit, MapEditorState state) => ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    children: [
      for (final (i, color) in PpColors.palette.indexed)
        Semantics(
          button: true,
          selected: state.color == i,
          label: 'Warna ${i + 1}',
          child: GestureDetector(
            onTap: () => cubit.setBrush(color: i),
            child: SizedBox(
              width: 48,
              child: Center(
                child: Container(
                  width: state.color == i ? 40 : 30,
                  height: state.color == i ? 40 : 30,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      for (var w = 1; w <= 3; w++)
        IconButton(
          tooltip: 'Kuas ukuran $w',
          isSelected: state.brush == w,
          color: state.brush == w ? PpColors.primary : null,
          icon: Icon(Icons.circle, size: 6.0 + w * 6),
          onPressed: () => cubit.setBrush(width: w),
        ),
    ],
  );
}

/// The picture of a component, or a grey tile while it has none.
class _Art extends StatelessWidget {
  final SvgCache cache;
  final String id;

  const _Art({required this.cache, required this.id});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cache,
    builder: (_, _) => PpArt(cache: cache, id: id, size: 34),
  );
}

/// Component artwork scaled into a square of [size].
class PpArt extends StatelessWidget {
  final SvgCache cache;
  final String id;
  final double size;

  const PpArt({
    super.key,
    required this.cache,
    required this.id,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _ArtPainter(cache, id)),
  );
}

class _ArtPainter extends CustomPainter {
  final SvgCache cache;
  final String id;

  _ArtPainter(this.cache, this.id) : super(repaint: cache);

  @override
  void paint(Canvas canvas, Size size) {
    final info = cache.picture(id);
    if (info == null || info.size.isEmpty) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
        Paint()..color = const Color(0xFFBDBDBD),
      );
      return;
    }
    final scale = min(
      size.width / info.size.width,
      size.height / info.size.height,
    );
    canvas.translate(
      (size.width - info.size.width * scale) / 2,
      (size.height - info.size.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.drawPicture(info.picture);
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.id != id || old.cache != cache;
}

class _NameDialog extends StatefulWidget {
  final String title;
  final String initial;

  const _NameDialog({required this.title, required this.initial});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const ValueKey('pp-name-field'),
      controller: _controller,
      autofocus: true,
      maxLength: 24,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Simpan'),
      ),
    ],
  );
}
