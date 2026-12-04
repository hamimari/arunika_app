import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/report/bloc/learning_report_cubit.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/data/report_models.dart';
import 'package:arunika_app/features/report/ui/huruf_report_screen.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_copy.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:arunika_app/presentation/screens/angka/angka_report_screen.dart';
import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:arunika_app/presentation/screens/widgets/parental_gate_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Tumbuh › Belajar: the week, the Huruf and Angka cards and the summary
/// switch.
class BelajarReportView extends StatefulWidget {
  final Future<String> Function() deviceId;

  const BelajarReportView({super.key, this.deviceId = reportDeviceId});

  @override
  State<BelajarReportView> createState() => _BelajarReportViewState();
}

class _BelajarReportViewState extends State<BelajarReportView> {
  String? _ownDevice;

  @override
  void initState() {
    super.initState();
    widget.deviceId().then((id) {
      if (mounted) setState(() => _ownDevice = id);
    }, onError: (_) {});
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LearningReportCubit, LearningState>(
      listenWhen: (a, b) => a.saveFailures != b.saveFailures,
      listener: (_, __) => _say(AppStrings.reportSummaryFailed),
      builder: (context, state) {
        final cubit = context.read<LearningReportCubit>();
        final report = state.report;
        if (report == null) {
          if (state.status == LearningStatus.error) {
            return ErrorRetryView(
              message: AppStrings.reportLoadError,
              onRetry: cubit.load,
            );
          }
          return const Center(
            child: CircularProgressIndicator(color: AppColors.ctaRust),
          );
        }
        return RefreshIndicator(
          color: AppColors.ctaRust,
          onRefresh: cubit.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _weeklyCard(cubit, state, report),
              const SizedBox(height: 16),
              if (report.isEmpty)
                ..._neverPlayed(report)
              else ...[
                if (report.features.isNotEmpty) ...[
                  Text(
                    AppStrings.reportSection,
                    style: reportText(
                      13,
                      color: ReportColors.muted,
                      weight: FontWeight.w700,
                    ).copyWith(letterSpacing: 0.4),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final f in report.features) ...[
                  _featureCard(report, f),
                  const SizedBox(height: 10),
                ],
                if (!report.premium && report.features.isNotEmpty) ...[
                  ReportLockCard(
                    bold: AppStrings.reportBannerBold,
                    button: false,
                    onTap: () => context.push('/premium'),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (state.weeklySummary != null) _summarySwitch(cubit, state),
            ],
          ),
        );
      },
    );
  }

  Widget _weeklyCard(
    LearningReportCubit cubit,
    LearningState state,
    LearningReport r,
  ) {
    final w = r.weekly;
    final favourite = favouriteName(w.favourite);
    final devices = deviceSentence(w.devices, _ownDevice);
    final note = minutesNote(w, r.from);
    Widget chevron(IconData icon, String label, VoidCallback? onPressed) =>
        IconButton(
          tooltip: label,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: onPressed,
          icon: Icon(icon),
        );
    Widget tile(String value, String label, [String unit = '']) => ReportTile(
      value: value,
      unit: unit,
      label: label,
      color: Colors.white,
      labelColor: ReportColors.weeklyLabel,
      valueSize: 24,
    );
    return ReportCard(
      color: ReportColors.weeklyBg,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      weekTitle(r, DateTime.now()),
                      style: reportText(16, weight: FontWeight.w700),
                    ),
                    Text(
                      updatedLine(r.generatedAt, savedAt: state.savedAt),
                      style: reportText(12, color: ReportColors.muted),
                    ),
                  ],
                ),
              ),
              chevron(
                Icons.chevron_left_rounded,
                AppStrings.reportPrevWeek,
                r.prevWeek == null ? null : cubit.previousWeek,
              ),
              chevron(
                Icons.chevron_right_rounded,
                AppStrings.reportNextWeek,
                r.isCurrent ? null : cubit.nextWeek,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tile(
                '${w.minutes}',
                minutesLabel(w.minutes, w.minutesPrev),
                AppStrings.reportMinutesUnit,
              ),
              const SizedBox(width: 8),
              tile('${w.activeDays}', AppStrings.reportActiveDaysOfSeven),
              const SizedBox(width: 8),
              tile('${w.devices.length}', AppStrings.reportDevices),
            ],
          ),
          const SizedBox(height: 10),
          if (!w.hasActivity)
            Text(
              AppStrings.reportNoActivity,
              style: reportText(13, color: ReportColors.weeklyText),
            )
          else
            Text.rich(
              TextSpan(
                style: reportText(13, color: ReportColors.weeklyText),
                children: [
                  if (favourite != null) ...[
                    const TextSpan(text: AppStrings.reportFavourite),
                    TextSpan(
                      text: favourite,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: '. '),
                  ],
                  if (devices != null) TextSpan(text: devices),
                ],
              ),
            ),
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(note, style: reportText(12, color: ReportColors.weeklyLabel)),
          ],
        ],
      ),
    );
  }

  Widget _featureCard(LearningReport report, FeatureCard f) {
    final huruf = f.feature == 'huruf';
    final ink = huruf ? ReportColors.hurufInk : ReportColors.angkaInk;
    final subtitle = !f.playedThisWeek
        ? AppStrings.reportNotPlayed
        : huruf
        ? AppStrings.reportStrongLetters(f.strongLetters)
        : angkaRangeText(f.min, f.max);
    final progress = huruf
        ? (f.totalLetters == 0 ? 0.0 : f.strongLetters / f.totalLetters)
        : (f.levelsTotal == 0 ? 0.0 : f.levelsDone / f.levelsTotal);
    final tip = f.tipLocked ? AppStrings.reportTipLocked : f.tip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('report-card-${f.feature}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => huruf
                ? ParentalGateGuard(
                    child: HurufReportScreen(
                      week: report.isCurrent ? null : report.week,
                      childName: report.childName,
                    ),
                  )
                : AngkaReportScreen(
                    week: report.isCurrent ? null : report.week,
                    childName: report.childName,
                  ),
          ),
        ),
        child: ReportCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: huruf
                          ? ReportColors.hurufTint
                          : ReportColors.angkaTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      huruf ? 'Bb' : '12',
                      style: reportText(
                        15,
                        color: ink,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          huruf
                              ? AppStrings.reportHuruf
                              : AppStrings.reportAngka,
                          style: reportText(15, weight: FontWeight.w700),
                        ),
                        Text(
                          subtitle,
                          style: reportText(12, color: ReportColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    huruf
                        ? '${f.strongLetters}/${f.totalLetters}'
                        : '${f.min}–${f.max}',
                    style: reportText(13, color: ink, weight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  color: ink,
                  backgroundColor: ReportColors.track,
                ),
              ),
              if (tip != null) ...[
                const SizedBox(height: 8),
                Text(
                  tip,
                  style: reportText(
                    12,
                    color: f.tipLocked
                        ? ReportColors.tipLocked
                        : ReportColors.tipText,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _neverPlayed(LearningReport r) => [
    Text(
      AppStrings.reportNeverPlayed(r.childName),
      textAlign: TextAlign.center,
      style: reportText(14, color: ReportColors.muted),
    ),
    const SizedBox(height: 12),
    SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.ctaRust),
        onPressed: () =>
            MainShell.shellKey.currentState?.switchTab(MainShellTab.belajar),
        child: Text(
          AppStrings.reportOpenBelajar,
          style: AppTextStyles.button.copyWith(color: Colors.white),
        ),
      ),
    ),
    const SizedBox(height: 16),
  ];

  Widget _summarySwitch(LearningReportCubit cubit, LearningState state) =>
      ReportCard(
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Material(
          color: Colors.transparent,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              AppStrings.reportSummaryTitle,
              style: reportText(14, weight: FontWeight.w600),
            ),
            subtitle: Text(
              AppStrings.reportSummaryBody,
              style: reportText(12, color: ReportColors.muted),
            ),
            value: state.weeklySummary!,
            onChanged: (on) async {
              if (await cubit.setWeeklySummary(on) && mounted) {
                _say(
                  on ? AppStrings.reportSummaryOn : AppStrings.reportSummaryOff,
                );
              }
            },
          ),
        ),
      );
}
