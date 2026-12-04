import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/features/report/bloc/learning_report_cubit.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_copy.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Beranda's "Minggu ini". Hidden until the current week's report is in.
class HomeWeekCard extends StatefulWidget {
  final Future<String> Function() deviceId;
  final VoidCallback? onOpen;

  const HomeWeekCard({super.key, this.deviceId = reportDeviceId, this.onOpen});

  @override
  State<HomeWeekCard> createState() => _HomeWeekCardState();
}

class _HomeWeekCardState extends State<HomeWeekCard> {
  String? _ownDevice;

  @override
  void initState() {
    super.initState();
    widget.deviceId().then((id) {
      if (mounted) setState(() => _ownDevice = id);
    }, onError: (_) {});
  }

  void _open() => widget.onOpen != null
      ? widget.onOpen!()
      : MainShell.shellKey.currentState?.openTumbuh();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LearningReportCubit?>();
    if (cubit == null) return const SizedBox.shrink();
    return BlocBuilder<LearningReportCubit, LearningState>(
      bloc: cubit,
      builder: (context, state) {
        final report = state.current;
        if (report == null) return const SizedBox.shrink();
        final w = report.weekly;
        final labels = deviceLabels(w.devices, _ownDevice);
        Widget tile(int value, String label, Color color, Color labelColor) =>
            ReportTile(
              value: '$value',
              label: label,
              color: color,
              labelColor: labelColor,
              valueSize: 20,
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: GestureDetector(
            onTap: _open,
            child: ReportCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.reportThisWeek,
                          style: reportText(15, weight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                        ),
                        onPressed: _open,
                        child: Text(
                          AppStrings.reportHomeLink,
                          style: reportText(
                            12,
                            color: ReportColors.link,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!w.hasActivity)
                    Text(
                      AppStrings.reportNoActivity,
                      style: reportText(13, color: ReportColors.muted),
                    )
                  else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        tile(
                          w.found,
                          AppStrings.reportFound,
                          ReportColors.hurufTint,
                          ReportColors.hurufLabel,
                        ),
                        const SizedBox(width: 8),
                        tile(
                          w.activeDays,
                          AppStrings.reportHomeDays,
                          ReportColors.angkaTint,
                          ReportColors.angkaInk,
                        ),
                        const SizedBox(width: 8),
                        tile(
                          w.minutes,
                          AppStrings.reportHomeMinutes,
                          ReportColors.weeklyBg,
                          ReportColors.weeklyLabel,
                        ),
                      ],
                    ),
                    if (labels.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${AppStrings.reportPlayedOn} ${joinNames(labels)}',
                        style: reportText(12, color: ReportColors.muted),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
