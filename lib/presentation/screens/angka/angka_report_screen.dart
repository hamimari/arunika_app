import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/report/bloc/feature_report_cubit.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/data/report_repository.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/screens/angka/angka_widgets.dart';
import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Lancar ≥ 85, Hampir 60–84, Perlu latihan < 60.
enum AngkaFluency { fluent, almost, practice }

AngkaFluency angkaFluency(int pct) => pct >= 85
    ? AngkaFluency.fluent
    : pct >= 60
    ? AngkaFluency.almost
    : AngkaFluency.practice;

/// Tumbuh › Belajar › Laporan Angka: the child's level, stars and days
/// played, first-try accuracy per count and per answer method, and a tip
/// to try at home.
class AngkaReportScreen extends StatefulWidget {
  /// The ISO week shown; null is the current one.
  final String? week;
  final String childName;
  final Future<AngkaWeekReport> Function()? load;

  const AngkaReportScreen({
    super.key,
    this.week,
    this.childName = 'Si kecil',
    this.load,
  });

  @override
  State<AngkaReportScreen> createState() => _AngkaReportScreenState();
}

class _AngkaReportScreenState extends State<AngkaReportScreen> {
  late final _cubit = FeatureReportCubit<AngkaWeekReport>(
    widget.load ?? () => locator<ReportRepository>().angka(widget.week),
  )..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.childName;
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        child:
            BlocBuilder<
              FeatureReportCubit<AngkaWeekReport>,
              FeatureReportState<AngkaWeekReport>
            >(
              bloc: _cubit,
              builder: (context, state) {
                final header = _Header(child: name);
                if (state.failed) {
                  return Column(
                    children: [
                      Padding(padding: const EdgeInsets.all(16), child: header),
                      Expanded(
                        child: ErrorRetryView(
                          message: AppStrings.angkaReportError,
                          onRetry: _cubit.load,
                        ),
                      ),
                    ],
                  );
                }
                final r = state.data;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    header,
                    const SizedBox(height: 16),
                    if (r == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.ctaRust,
                          ),
                        ),
                      )
                    else
                      ..._sections(r, name),
                  ],
                );
              },
            ),
      ),
    );
  }

  List<Widget> _sections(AngkaWeekReport r, String name) {
    final perCount = r.perCount;
    final weak = [...r.weakCounts]..sort();
    final answered = perCount?.any((c) => c.pct != null) ?? false;
    return [
      _Card(
        child: Column(
          children: [
            Row(
              children: [
                AngkaRangeBadge(label: '${r.min}–${r.max}', strong: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.angkaReportLevel(r.level, r.age),
                        style: AppTextStyles.heading.copyWith(fontSize: 17),
                      ),
                      Text(
                        r.min <= 1
                            ? AppStrings.angkaReportStageRange(r.max)
                            : AppStrings.angkaReportStageRangeFrom(
                                r.min,
                                r.max,
                              ),
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Stat(
                  value: '${r.levelsDone} dari ${r.levelsTotal}',
                  label: AppStrings.angkaReportLevelsDone,
                ),
                _Stat(
                  value: '${r.stars} ★',
                  label: 'dari ${r.starsMax} ${AppStrings.angkaReportStars}',
                ),
                _Stat(
                  value: '${r.daysPlayedWeek} hari',
                  label: r.isCurrentWeek
                      ? AppStrings.angkaReportDays
                      : AppStrings.reportDaysPast,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (perCount == null)
        ReportLockCard(
          bold: AppStrings.reportAngkaLockBold,
          onTap: () => context.push('/premium'),
        )
      else ...[
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.angkaReportPerCount,
                style: AppTextStyles.heading.copyWith(fontSize: 17),
              ),
              Text(
                AppStrings.angkaReportPerCountNote,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 12),
              for (final c in perCount) _CountRow(c),
              if (!answered)
                Text(
                  AppStrings.angkaReportEmpty,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textMedium,
                  ),
                )
              else if (weak.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  AppStrings.angkaReportWeak(name, _join(weak)),
                  key: const ValueKey('angka-report-weak'),
                  style: AppTextStyles.body,
                ),
              ],
            ],
          ),
        ),
        if (r.perMethod.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.angkaReportModes,
                  style: AppTextStyles.heading.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final m in r.perMethod)
                      _Stat(
                        value: m.pct == null ? '–' : '${m.pct}%',
                        label: [
                          m.mode == 'pick3'
                              ? AppStrings.angkaReportModePick
                              : AppStrings.angkaReportModePad,
                          AppStrings.angkaReportLevels(m.levels),
                        ].where((t) => t.isNotEmpty).join('\n'),
                      ),
                  ],
                ),
                if (r.perMethod.length > 1) ...[
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.angkaReportModeNote(name),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.angkaReportTracing,
                      style: AppTextStyles.heading.copyWith(fontSize: 17),
                    ),
                  ),
                  Text(
                    AppStrings.angkaRapiProgress(r.digitsDone.length),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AngkaDigitChips(done: r.digitsDone),
              const SizedBox(height: 8),
              Text(
                AppStrings.angkaReportTracingNote,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textMedium,
                ),
              ),
            ],
          ),
        ),
        if (r.tip != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AngkaColors.peach,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: AppColors.ctaRust,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${AppStrings.angkaReportTipTitle}\n',
                          style: AppTextStyles.subheading,
                        ),
                        TextSpan(text: r.tip, style: AppTextStyles.body),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ];
  }

  /// "4 dan 5", "3, 4 dan 5".
  static String _join(List<int> xs) => xs.length == 1
      ? '${xs.first}'
      : '${xs.sublist(0, xs.length - 1).join(', ')} dan ${xs.last}';
}

class _Header extends StatelessWidget {
  final String child;

  const _Header({required this.child});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AngkaSquareButton(
          icon: Icons.chevron_left_rounded,
          label: 'Kembali ke Tumbuh',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.angkaReportEyebrow(child),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textMedium,
                ),
              ),
              Text(
                AppStrings.angkaReportTitle,
                style: AppTextStyles.displayLarge.copyWith(fontSize: 24),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(22),
    ),
    child: child,
  );
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppTextStyles.heading.copyWith(fontSize: 18)),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(color: AppColors.textMedium),
        ),
      ],
    ),
  );
}

class _CountRow extends StatelessWidget {
  final ReportCount c;

  const _CountRow(this.c);

  @override
  Widget build(BuildContext context) {
    final pct = c.pct;
    final f = switch (c.state) {
      ReportState.strong => AngkaFluency.fluent,
      ReportState.nearly => AngkaFluency.almost,
      ReportState.practice => AngkaFluency.practice,
      null => null,
    };
    final (bar, fg, tag) = switch (f) {
      AngkaFluency.fluent => (
        AngkaColors.blue,
        AngkaColors.blue,
        AppStrings.angkaReportFluent,
      ),
      AngkaFluency.almost => (
        const Color(0xFFD99A1E),
        const Color(0xFF8A5A00),
        AppStrings.angkaReportAlmost,
      ),
      AngkaFluency.practice => (
        AppColors.ctaRust,
        const Color(0xFFA3460F),
        AppStrings.angkaReportPractice,
      ),
      null => (
        AngkaColors.track,
        AppColors.textMedium,
        AppStrings.angkaReportNoData,
      ),
    };
    return Semantics(
      label: 'Jumlah ${c.count}: ${pct == null ? tag : '$pct persen, $tag'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '${c.count}',
                style: AppTextStyles.heading.copyWith(fontSize: 18),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (pct ?? 0) / 100,
                  minHeight: 8,
                  color: bar,
                  backgroundColor: AngkaColors.track,
                ),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                pct == null ? '–' : '$pct%',
                textAlign: TextAlign.right,
                style: AppTextStyles.subheading,
              ),
            ),
            SizedBox(
              width: 92,
              child: Text(
                tag,
                textAlign: TextAlign.right,
                style: AppTextStyles.caption.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
