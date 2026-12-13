import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/data/models/response/angka_response.dart';
import 'package:arunika_app/presentation/screens/angka/angka_cubit.dart';
import 'package:arunika_app/presentation/screens/angka/angka_widgets.dart';
import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
  const AngkaReportScreen({super.key});

  @override
  State<AngkaReportScreen> createState() => _AngkaReportScreenState();
}

class _AngkaReportScreenState extends State<AngkaReportScreen> {
  late Future<AngkaReport> _report = _load();

  Future<AngkaReport> _load() async {
    final cubit = context.read<AngkaCubit>();
    if (cubit.childId == null) await cubit.load();
    return cubit.report();
  }

  @override
  Widget build(BuildContext context) {
    final name = context.select<AngkaCubit, String>(
      (c) => c.state.childName.isEmpty ? 'Si kecil' : c.state.childName,
    );
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        child: FutureBuilder<AngkaReport>(
          future: _report,
          builder: (context, snap) {
            final header = _Header(child: name);
            if (snap.hasError) {
              return Column(
                children: [
                  Padding(padding: const EdgeInsets.all(16), child: header),
                  Expanded(
                    child: ErrorRetryView(
                      message: AppStrings.angkaReportError,
                      onRetry: () => setState(() => _report = _load()),
                    ),
                  ),
                ],
              );
            }
            final r = snap.data;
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

  List<Widget> _sections(AngkaReport r, String name) {
    final weak = r.weakCounts;
    final answered = r.perCount.any((c) => c.attempts > 0);
    // Everything that can be traced, and anything traced before it was hidden.
    final traced = r.tracingDone.toSet();
    final tracingNumbers = {
      for (final n in context.read<AngkaCubit>().state.numbers)
        if (n.traceable) n.value,
      ...traced,
    }.toList()..sort();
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
                  label: AppStrings.angkaReportDays,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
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
            for (final c in r.perCount) _CountRow(c),
            if (!answered)
              Text(
                AppStrings.angkaReportEmpty,
                style: AppTextStyles.body.copyWith(color: AppColors.textMedium),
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
      if (r.perMode.isNotEmpty) ...[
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
                  for (final m in r.perMode)
                    _Stat(
                      value: m.pct == null ? '–' : '${m.pct}%',
                      label: [
                        m.mode == AngkaAnswerMode.pick3
                            ? AppStrings.angkaReportModePick
                            : AppStrings.angkaReportModePad,
                        AppStrings.angkaReportLevels(m.levels),
                      ].where((t) => t.isNotEmpty).join('\n'),
                    ),
                ],
              ),
              if (r.perMode.length > 1) ...[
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
                  AppStrings.angkaRapiProgress(
                    traced.length,
                    tracingNumbers.length,
                  ),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AngkaDigitChips(numbers: tracingNumbers, done: r.tracingDone),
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
                    TextSpan(
                      text: AppStrings.angkaReportTip(
                        name,
                        weak.isNotEmpty ? weak.last : r.max,
                      ),
                      style: AppTextStyles.body,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
  final AngkaCountAccuracy c;

  const _CountRow(this.c);

  @override
  Widget build(BuildContext context) {
    final pct = c.pct;
    final f = pct == null ? null : angkaFluency(pct);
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

/// The Tumbuh tab's "Belajar" card, linking to Laporan Angka. Shown when
/// Belajar Angka is on and has loaded for the child.
class BelajarReportCard extends StatelessWidget {
  const BelajarReportCard({super.key});

  @override
  Widget build(BuildContext context) {
    AngkaCubit? cubit;
    try {
      cubit = context.read<AngkaCubit>();
    } catch (_) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<AngkaCubit, AngkaState>(
      bloc: cubit,
      builder: (context, state) {
        if (state.status != AngkaStatus.loaded || state.levels.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              key: const ValueKey('belajar-report-card'),
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'angka-report'),
                  builder: (_) => BlocProvider.value(
                    value: cubit!,
                    child: const AngkaReportScreen(),
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    AngkaRangeBadge(
                      label: AppStrings.angkaAgeBadge(state.currentAge),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.belajarReportCardTitle,
                            style: AppTextStyles.caption.copyWith(
                              color: AngkaColors.blueText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            AppStrings.angkaReportTitle,
                            style: AppTextStyles.heading.copyWith(fontSize: 17),
                          ),
                          Text(
                            AppStrings.belajarReportCardBody,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
