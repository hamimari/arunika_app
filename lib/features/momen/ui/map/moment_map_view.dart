import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_map_cubit.dart';
import 'package:arunika_app/features/momen/bloc/moment_timeline_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/map/month_sheet.dart';
import 'package:arunika_app/features/momen/ui/map/year_map_canvas.dart';
import 'package:arunika_app/features/momen/ui/all_moments_screen.dart';
import 'package:arunika_app/features/momen/ui/letters_screen.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_storage_screen.dart';
import 'package:arunika_app/features/momen/ui/monthly_photo_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/features/report/ui/tumbuh_screen.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Tumbuh › Momen: the map is the only view (design MtPeta, PRD R9.1).
class MomentMapView extends StatelessWidget {
  /// What the list cubit knows: the monthly photo prompt and the ideas.
  final TimelineState timeline;
  const MomentMapView({super.key, required this.timeline});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => MomentMapCubit(
      repo: locator<MomenRepository>(),
      content: locator<MomenContentRepository>(),
      hiddenEvents: (id) async =>
          (await locator<MomenApi>().settings(id)).hiddenEvents,
    )..load(),
    child: _Map(timeline),
  );
}

class _Map extends StatefulWidget {
  final TimelineState timeline;
  const _Map(this.timeline);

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
    final at =
        MapLayout.stops[map.current?.index ?? 0].dy *
        _width /
        MapLayout.size.width;
    final p = _scroll.position;
    final to = (at - p.viewportDimension / 2).clamp(0.0, p.maxScrollExtent);
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    } else {
      _scroll.jumpTo(to);
    }
  }

  String? _measurement(MapStop stop) {
    final inMonth =
        (context.read<GrowthCubit?>()?.state.measurements ?? const []).where((
          m,
        ) {
          final d = MomenAge.day(m.measuredOn);
          return !d.isBefore(stop.start) && !d.isAfter(stop.end);
        }).toList()..sort((a, b) => b.measuredOn.compareTo(a.measuredOn));
    if (inMonth.isEmpty) return null;
    final m = inMonth.first;
    String n(double v) =>
        v.toStringAsFixed(1).replaceAll('.0', '').replaceAll('.', ',');
    final values = [
      if (m.weightKg != null) '${n(m.weightKg!)} kg',
      if (m.heightCm != null) '${n(m.heightCm!)} cm',
    ];
    return 'Pengukuran ${MomenAge.dayMonth(m.measuredOn)}: ${values.join(' · ')}';
  }

  void _openMonth(MapStop stop, DateTime today) {
    final flags = locator<FeatureFlagsNotifier>();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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

  Widget _yearRow(YearMap map, int total) => SizedBox(
    height: 48,
    child: Row(
      children: [
        Expanded(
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
                    selectedColor: const Color(0xFF231F1C),
                    backgroundColor: const Color(0xFFEFE7DE),
                    labelStyle: reportText(
                      13,
                      color: y == map.year
                          ? Colors.white
                          : const Color(0xFF4A423C),
                      weight: FontWeight.w600,
                    ),
                    onSelected: (_) =>
                        context.read<MomentMapCubit>().selectYear(y),
                  ),
                ),
            ],
          ),
        ),
        Text('$total momen', style: reportText(12, color: ReportColors.muted)),
        PopupMenuButton<String>(
          tooltip: 'Menu Momen',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(Icons.more_horiz),
          onSelected: (v) => pushMomen(
            context,
            v == 'all' ? const AllMomentsScreen() : const MomenStorageScreen(),
          ),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'all', child: Text('Semua momen')),
            PopupMenuItem(
              value: 'storage',
              child: Text('Penyimpanan dan cadangan'),
            ),
          ],
        ),
      ],
    ),
  );

  /// The prompt that used to sit on top of the list.
  Widget _monthly(TimelineState t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => pushMomen(context, MonthlyPhotoScreen(monthN: t.monthlyN!)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFDEBDD),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            const Icon(Icons.photo_camera_outlined, color: MomenColors.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${t.childName} genap ${t.monthlyN} bulan hari ini! Ambil foto bulanan.',
                style: reportText(13, weight: FontWeight.w700),
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF9A4410)),
          ],
        ),
      ),
    ),
  );

  /// An empty map still has ideas to start from (PRD R1.5).
  Widget _ideas(TimelineState t) => t.ideas.isEmpty
      ? const SizedBox.shrink()
      : SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final i in t.ideas)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 8),
                  child: ActionChip(
                    label: Text(i.text),
                    onPressed: () => openMomentEditor(
                      context,
                      prefill: EditorPrefill(
                        tag: i.tag,
                        title: i.text,
                        milestoneLabel: i.milestoneLabel,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<MomentMapCubit, MomentMapState>(
        builder: (context, s) {
          final map = s.map;
          if (!s.loaded)
            return const Center(child: CircularProgressIndicator());
          if (map == null) return const SizedBox.shrink();
          if (_scrolled != map.year) {
            _scrolled = map.year;
            WidgetsBinding.instance.addPostFrameCallback((_) => _centre(map));
          }
          return Column(
            children: [
              if (widget.timeline.monthlyN != null) _monthly(widget.timeline),
              _LettersRow(map: map),
              _yearRow(map, s.total),
              if (s.total == 0) _ideas(widget.timeline),
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      _width = box.maxWidth;
                      return SingleChildScrollView(
                        controller: _scroll,
                        child: YearMapCanvas(
                          map: map,
                          theme: s.theme!,
                          childName: s.child!.name,
                          onStop: (i) =>
                              _openMonth(map.stops[i], DateTime.now()),
                          onLetters: () =>
                              pushMomen(context, const LettersScreen()),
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
                    Expanded(
                      child: MomenButton(
                        'Tambah momen',
                        icon: Icons.add,
                        onTap: () => openMomentEditor(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      tooltip: 'Ke bulan ini',
                      iconSize: 22,
                      constraints: const BoxConstraints(
                        minWidth: 52,
                        minHeight: 52,
                      ),
                      onPressed: () async {
                        await context.read<MomentMapCubit>().selectYear(
                          map.maxYear,
                        );
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          final now = context.mounted
                              ? context.read<MomentMapCubit>().state.map
                              : null;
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

/// The row above the map that leads to Surat untuk anak (PRD R6.4).
class _LettersRow extends StatelessWidget {
  final YearMap map;
  const _LettersRow({required this.map});

  String get _sub {
    if (map.sealedLetters == 0 && map.openedLetters == 0)
      return 'Tulis surat pertama';
    return [
      if (map.sealedLetters > 0) '${map.sealedLetters} tersegel',
      if (map.openedLetters > 0) '${map.openedLetters} sudah dibuka',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => pushMomen(context, const LettersScreen()),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.mail_outline, color: Color(0xFFC0392B)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Surat untuk anak',
                    style: reportText(14, weight: FontWeight.w700),
                  ),
                  Text(
                    _sub,
                    style: reportText(12, color: const Color(0xFF7A6A4E)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF7A6A4E)),
          ],
        ),
      ),
    ),
  );
}
