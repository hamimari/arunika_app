import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/ui/huruf_settings_section.dart';
import 'package:arunika_app/features/report/bloc/feature_report_cubit.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_copy.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// "Laporan huruf", for parents; open it behind ParentalGateGuard.
class HurufReportScreen extends StatefulWidget {
  final String? week;
  final String childName;
  final Future<HurufReport> Function()? load;

  /// Replaced in widget tests; null shows settings when Berburu Huruf is on.
  final Widget Function(bool premium)? settings;

  const HurufReportScreen({
    super.key,
    this.week,
    this.childName = 'Si kecil',
    this.load,
    this.settings,
  });

  @override
  State<HurufReportScreen> createState() => _HurufReportScreenState();
}

class _HurufReportScreenState extends State<HurufReportScreen> {
  late final _cubit = FeatureReportCubit<HurufReport>(
    widget.load ?? () => locator<ReportRepository>().huruf(widget.week),
  )..load();
  late final Future<String?> _childId =
      widget.settings == null &&
          locator.isRegistered<FeatureFlagsNotifier>() &&
          locator<FeatureFlagsNotifier>().berburuHurufEnabled
      ? GrowthCubit.firstChildId()
      : Future.value(null);
  String? _selected;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReportColors.page,
      body: SafeArea(
        child:
            BlocBuilder<
              FeatureReportCubit<HurufReport>,
              FeatureReportState<HurufReport>
            >(
              bloc: _cubit,
              builder: (context, state) {
                final r = state.data;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    _header(r),
                    const SizedBox(height: 16),
                    if (state.failed)
                      SizedBox(
                        height: 360,
                        child: ErrorRetryView(
                          message: AppStrings.reportNeedsInternet,
                          onRetry: _cubit.load,
                        ),
                      )
                    else if (r == null)
                      const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.ctaRust,
                        ),
                      )
                    else
                      ..._body(r),
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _header(HurufReport? r) => Row(
    children: [
      Semantics(
        button: true,
        label: 'Kembali',
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: ReportColors.shadow,
          ),
          child: IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      const SizedBox(width: 12),
      CircleAvatar(
        radius: 22,
        backgroundColor: const Color(0xFFF3E3D3),
        child: Text(
          widget.childName.isEmpty ? '?' : widget.childName[0].toUpperCase(),
          style: reportText(16, weight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.reportHurufTitle(widget.childName),
              style: reportText(19, weight: FontWeight.w700),
            ),
            Text(
              r == null
                  ? 'Untuk Ayah Bunda'
                  : AppStrings.reportForParents(weekRange(r.from, r.to)),
              style: reportText(12, color: ReportColors.muted),
            ),
          ],
        ),
      ),
    ],
  );

  List<Widget> _body(HurufReport r) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReportTile(
          value: '${r.found}',
          label: AppStrings.reportFound,
          color: ReportColors.hurufTint,
          labelColor: ReportColors.hurufLabel,
        ),
        const SizedBox(width: 8),
        ReportTile(
          value: '${r.lettersRecognised}',
          label: AppStrings.reportLettersRecognised,
          color: ReportColors.peach,
          labelColor: ReportColors.peachText,
        ),
        const SizedBox(width: 8),
        ReportTile(
          value: '${r.built}',
          label: AppStrings.reportWordsBuilt,
          color: ReportColors.angkaTint,
          labelColor: ReportColors.angkaInk,
        ),
      ],
    ),
    const SizedBox(height: 12),
    if (r.mastery == null)
      ReportLockCard(
        bold: AppStrings.reportHurufLockBold,
        onTap: () => context.push('/premium'),
      )
    else ...[
      _mastery(r.mastery!),
      const SizedBox(height: 12),
      _goals(r.goals ?? const []),
      if (r.tip != null) ...[
        const SizedBox(height: 12),
        ReportCard(
          color: ReportColors.hurufTint,
          shadow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.reportNextTip,
                style: reportText(
                  15,
                  color: ReportColors.hurufInk,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                r.tip!,
                style: reportText(13, color: ReportColors.hurufLabel),
              ),
            ],
          ),
        ),
      ],
    ],
    const SizedBox(height: 16),
    if (widget.settings != null)
      widget.settings!(r.premium)
    else
      FutureBuilder<String?>(
        future: _childId,
        builder: (context, snap) => snap.data == null
            ? const SizedBox.shrink()
            : HurufSettingsSection(
                repository: locator<BhRepository>(),
                childId: snap.data!,
                childName: widget.childName,
                premium: r.premium,
              ),
      ),
  ];

  static (Color, Color) _colors(ReportState s) => switch (s) {
    ReportState.strong => (ReportColors.strong, ReportColors.strongText),
    ReportState.nearly => (ReportColors.nearly, ReportColors.nearlyText),
    ReportState.practice => (ReportColors.practice, ReportColors.practiceText),
  };

  Widget _mastery(List<LetterMastery> letters) {
    if (letters.isEmpty) return const SizedBox.shrink();
    final selected = letters.firstWhere(
      (m) => m.letter == _selected,
      orElse: () => letters.firstWhere(
        (m) => m.state == ReportState.strong,
        orElse: () => letters.firstWhere(
          (m) => m.attempts > 0,
          orElse: () => letters.first,
        ),
      ),
    );
    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, color: color),
        const SizedBox(width: 4),
        Text(label, style: reportText(11, color: ReportColors.muted)),
      ],
    );
    return ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.reportMastery,
                  style: reportText(15, weight: FontWeight.w700),
                ),
              ),
              Text(
                AppStrings.reportMasteryHint,
                style: reportText(11, color: ReportColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 40,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              for (final m in letters)
                Semantics(
                  button: true,
                  selected: m.letter == selected.letter,
                  label: 'Huruf ${m.letter}, ${stateName(m.state)}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('report-letter-${m.letter}'),
                    onTap: () => setState(() => _selected = m.letter),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _colors(m.state).$1,
                        borderRadius: BorderRadius.circular(10),
                        border: m.letter == selected.letter
                            ? Border.all(color: ReportColors.ink, width: 2)
                            : null,
                      ),
                      child: Text(
                        m.letter,
                        style: reportText(
                          15,
                          color: _colors(m.state).$2,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: [
              legend(ReportColors.strong, AppStrings.reportStrong),
              legend(ReportColors.nearly, AppStrings.reportNearly),
              legend(ReportColors.practiceSwatch, AppStrings.reportPractice),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ReportColors.page,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(letterDetail(selected), style: reportText(13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _goals(List<ReportGoal> goals) => ReportCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.reportGoals,
          style: reportText(15, weight: FontWeight.w700),
        ),
        for (final g in goals)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    switch (g.status) {
                      'done' => '✓',
                      'progress' => '…',
                      _ => '○',
                    },
                    style: reportText(
                      13,
                      weight: FontWeight.w700,
                      color: switch (g.status) {
                        'done' => ReportColors.goalDone,
                        'progress' => ReportColors.goalProgress,
                        _ => ReportColors.goalNone,
                      },
                    ),
                  ),
                ),
                Expanded(child: Text(goalText(g), style: reportText(13))),
              ],
            ),
          ),
      ],
    ),
  );
}
