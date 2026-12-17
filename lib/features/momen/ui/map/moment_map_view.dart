import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_map_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/map/month_sheet.dart';
import 'package:arunika_app/features/momen/ui/map/year_map_canvas.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/features/report/ui/tumbuh_screen.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Tumbuh › Momen › Peta (design MtPeta).
class MomentMapView extends StatelessWidget {
  const MomentMapView({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => MomentMapCubit(
      repo: locator<MomenRepository>(),
      content: locator<MomenContentRepository>(),
      hiddenEvents: (id) async => (await locator<MomenApi>().settings(id)).hiddenEvents,
    )..load(),
    child: const _Map(),
  );
}

class _Map extends StatefulWidget {
  const _Map();

  @override
  State<_Map> createState() => _MapState();
}

class _MapState extends State<_Map> {
  final _scroll = ScrollController();

  /// The year the view has already scrolled to.
  int? _scrolled;
  double _width = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Puts the child's stone, or the start of a past year, in the middle.
  void _centre(YearMap map, {bool animate = false}) {
    if (!_scroll.hasClients) return;
    final at = MapLayout.stops[map.current?.index ?? 0].dy * _width / MapLayout.size.width;
    final p = _scroll.position;
    final to = (at - p.viewportDimension / 2).clamp(0.0, p.maxScrollExtent);
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      _scroll.animateTo(to, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    } else {
      _scroll.jumpTo(to);
    }
  }

  String? _measurement(MapStop stop) {
    final inMonth =
        (context.read<GrowthCubit?>()?.state.measurements ?? const [])
            .where((m) {
              final d = MomenAge.day(m.measuredOn);
              return !d.isBefore(stop.start) && !d.isAfter(stop.end);
            })
            .toList()
          ..sort((a, b) => b.measuredOn.compareTo(a.measuredOn));
    if (inMonth.isEmpty) return null;
    final m = inMonth.first;
    String n(double v) => v.toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', ',');
    final values = [if (m.weightKg != null) '${n(m.weightKg!)} kg', if (m.heightCm != null) '${n(m.heightCm!)} cm'];
    return 'Pengukuran ${MomenAge.dayMonth(m.measuredOn)}: ${values.join(' · ')}';
  }

  void _openMonth(MapStop stop, DateTime today) {
    final flags = locator<FeatureFlagsNotifier>();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => MonthSheet(
        stop: stop,
        today: today,
        measurement: _measurement(stop),
        onChart: flags.reportEnabled && flags.growthTrackingEnabled
            ? () {
                Navigator.pop(sheet);
                tumbuhSegment.value = TumbuhSegment.growth;
              }
            : null,
        onOpen: (id) {
          Navigator.pop(sheet);
          pushMomen(context, MomentDetailScreen(momentId: id));
        },
        onAdd: (date) {
          Navigator.pop(sheet);
          openMomentEditor(context, prefill: EditorPrefill(date: date));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<MomentMapCubit, MomentMapState>(
    builder: (context, s) {
      final map = s.map;
      if (!s.loaded) return const Center(child: CircularProgressIndicator());
      if (map == null) return const SizedBox.shrink();
      if (_scrolled != map.year) {
        _scrolled = map.year;
        WidgetsBinding.instance.addPostFrameCallback((_) => _centre(map));
      }
      return Column(
        children: [
          if (map.maxYear > 1)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (var y = 1; y <= map.maxYear; y++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Tahun $y'),
                        selected: y == map.year,
                        showCheckmark: false,
                        selectedColor: MomenColors.brand,
                        labelStyle: reportText(13, color: y == map.year ? Colors.white : const Color(0xFF231F1C), weight: FontWeight.w700),
                        onSelected: (_) => context.read<MomentMapCubit>().selectYear(y),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: LayoutBuilder(
                builder: (context, box) {
                  _width = box.maxWidth;
                  return SingleChildScrollView(
                    controller: _scroll,
                    child: YearMapCanvas(
                      map: map,
                      theme: s.theme!,
                      childName: s.child!.name,
                      onStop: (i) => _openMonth(map.stops[i], DateTime.now()),
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(child: MomenButton('Tambah momen', icon: Icons.add, onTap: () => openMomentEditor(context))),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Ke bulan ini',
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                  onPressed: () async {
                    await context.read<MomentMapCubit>().selectYear(map.maxYear);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final now = context.mounted ? context.read<MomentMapCubit>().state.map : null;
                      if (now != null) _centre(now, animate: true);
                    });
                    WidgetsBinding.instance.scheduleFrame();
                  },
                  icon: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
