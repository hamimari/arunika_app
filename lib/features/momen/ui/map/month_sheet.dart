import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/map/year_map_canvas.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';

/// One month of the map (design MtPetaBulan).
class MonthSheet extends StatelessWidget {
  final MapStop stop;
  final DateTime today;

  /// The latest measurement taken in this month, ready to show.
  final String? measurement;
  final ValueChanged<String> onOpen;

  /// null: the growth chart is not available.
  final VoidCallback? onChart;
  final ValueChanged<DateTime> onAdd;

  const MonthSheet({
    super.key,
    required this.stop,
    required this.today,
    required this.onOpen,
    required this.onAdd,
    this.measurement,
    this.onChart,
  });

  String get _range {
    final s = stop.start;
    final e = stop.end;
    final from = s.year == e.year
        ? MomenAge.dayMonth(s)
        : MomenAge.dateLabel(s);
    return '$from – ${MomenAge.dateLabel(e)}';
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            stop.months == 0 ? 'Bulan pertama' : 'Usia ${stop.months} bulan',
            style: reportText(18, weight: FontWeight.w700),
          ),
          Text(
            '$_range · ${stop.entries.length} momen',
            style: reportText(12, color: ReportColors.muted),
          ),
          if (stop.entries.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stop.entries.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final e = stop.entries[i];
                  final title = e.moment.body?.title ?? '';
                  return Semantics(
                    button: true,
                    label: e.locked ? '$title, terkunci' : title,
                    excludeSemantics: true,
                    onTap: () => onOpen(e.moment.id),
                    child: GestureDetector(
                      onTap: () => onOpen(e.moment.id),
                      child: SizedBox(
                        width: 110,
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: e.photo == null && !e.locked
                                  ? _NoteTile(
                                      label: e.moment.tag == MomentTag.ukur
                                          ? 'Ukur'
                                          : 'Catatan',
                                    )
                                  : PinPhoto(
                                      photo: e.photo,
                                      locked: e.locked,
                                      width: 110,
                                      height: 90,
                                    ),
                            ),
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: reportText(12, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (measurement != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.show_chart, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(measurement!, style: reportText(13))),
                if (onChart != null)
                  TextButton(
                    onPressed: onChart,
                    child: Text(
                      'Grafik',
                      style: reportText(
                        13,
                        color: ReportColors.link,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          // A moment cannot be dated in the future.
          if (stop.state != StopState.future) ...[
            const SizedBox(height: 14),
            MomenButton(
              'Tambah momen di bulan ini',
              icon: Icons.add,
              onTap: () => onAdd(
                stop.state == StopState.now ? MomenAge.day(today) : stop.start,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// A moment with no photo: a note, or a measurement saved from Pertumbuhan.
class _NoteTile extends StatelessWidget {
  final String label;
  const _NoteTile({required this.label});

  @override
  Widget build(BuildContext context) => Container(
    width: 110,
    height: 90,
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E8),
      border: Border.all(color: const Color(0xFFEBD9B4)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Stack(
      children: [
        const Center(
          child: Icon(
            Icons.sticky_note_2_outlined,
            size: 28,
            color: Color(0xFF8A6400),
          ),
        ),
        Positioned(
          left: 6,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: reportText(
                10,
                color: const Color(0xFF8A6400),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
