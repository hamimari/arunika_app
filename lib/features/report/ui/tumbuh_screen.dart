import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/ui/momen_timeline_view.dart';
import 'package:arunika_app/features/report/bloc/learning_report_cubit.dart';
import 'package:arunika_app/features/report/ui/belajar_report_view.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/screens/growth/growth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum TumbuhSegment { growth, momen, learning }

/// The open segment, kept while the app runs; push links and Beranda set it.
final tumbuhSegment = ValueNotifier(TumbuhSegment.learning);

/// The Tumbuh tab: Pertumbuhan and Belajar, whichever are switched on.
class TumbuhScreen extends StatelessWidget {
  final FeatureFlagsNotifier? flags;
  final Widget growth;
  final Widget embeddedGrowth;
  final Widget momen;
  final Widget learning;

  const TumbuhScreen({
    super.key,
    this.flags,
    this.growth = const GrowthScreen(),
    this.embeddedGrowth = const GrowthScreen(embedded: true),
    this.momen = const MomenTimelineView(),
    this.learning = const BelajarReportView(),
  });

  @override
  Widget build(BuildContext context) {
    final f = flags ?? locator<FeatureFlagsNotifier>();
    return ListenableBuilder(
      listenable: Listenable.merge([f, tumbuhSegment]),
      builder: (context, _) {
        if (!f.reportEnabled && !f.momenEnabled) return growth;
        final available = [
          if (f.reportEnabled && f.growthTrackingEnabled) TumbuhSegment.growth,
          if (f.momenEnabled) TumbuhSegment.momen,
          if (f.reportEnabled) TumbuhSegment.learning,
        ];
        final both = available.length > 1;
        final segment = available.contains(tumbuhSegment.value)
            ? tumbuhSegment.value
            : available.contains(TumbuhSegment.learning)
            ? TumbuhSegment.learning
            : available.first;
        return Scaffold(
          backgroundColor: ReportColors.page,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    children: [
                      const _Header(),
                      if (both) ...[
                        const SizedBox(height: 12),
                        _Segments(selected: segment, available: available),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: switch (segment) {
                    TumbuhSegment.growth => embeddedGrowth,
                    TumbuhSegment.momen => momen,
                    TumbuhSegment.learning => learning,
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final name = context.select<LearningReportCubit, String>(
      (c) => c.state.childName,
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            AppStrings.reportTumbuh,
            style: reportText(24, weight: FontWeight.w700),
          ),
        ),
        if (name.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: ReportColors.shadow,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: const Color(0xFFF3E3D3),
                  child: Text(
                    name[0].toUpperCase(),
                    style: reportText(13, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                Text(name, style: reportText(14, weight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Segments extends StatelessWidget {
  final TumbuhSegment selected;
  final List<TumbuhSegment> available;

  const _Segments({required this.selected, required this.available});

  @override
  Widget build(BuildContext context) {
    Widget segment(TumbuhSegment value, String label) {
      final on = value == selected;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tumbuhSegment.value = value,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: on
                    ? const [
                        BoxShadow(
                          color: Color(0x1F3C2814),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                style: reportText(14, weight: FontWeight.w600),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ReportColors.segmentBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final v in available)
            segment(v, switch (v) {
              TumbuhSegment.growth => AppStrings.reportSegmentGrowth,
              TumbuhSegment.momen => AppStrings.reportSegmentMomen,
              TumbuhSegment.learning => AppStrings.reportSegmentLearning,
            }),
        ],
      ),
    );
  }
}
