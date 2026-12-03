import 'dart:async';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/tracing/letter_trace_session.dart';
import 'package:arunika_app/core/tracing/stroke_evaluator.dart';
import 'package:arunika_app/core/tracing/svg_path.dart';
import 'package:arunika_app/data/models/response/angka_response.dart';
import 'package:arunika_app/data/models/response/huruf_response.dart';
import 'package:arunika_app/data/repositories/angka_repository.dart';
import 'package:arunika_app/presentation/screens/angka/angka_cubit.dart';
import 'package:arunika_app/presentation/screens/angka/angka_widgets.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:arunika_app/presentation/screens/huruf/tracing_canvas.dart';
import 'package:arunika_app/presentation/screens/widgets/error_retry_view.dart';
import 'package:arunika_app/presentation/screens/widgets/learning_feedback_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// "Angka 7": the numeral (with "Dengar bunyi") and Tebalkan, tracing the
/// digit — never scored, mirror writing accepted, direction guided rather
/// than marked wrong. 10 is traced as 1, then 0. When the digit can't be
/// traced (no guide, or tracing is off for this child) a note says why.
class AngkaNumberScreen extends StatefulWidget {
  final int value;

  /// Audio player; tests pass a fake.
  final HurufAudio Function()? audioFactory;

  const AngkaNumberScreen({super.key, required this.value, this.audioFactory});

  @override
  State<AngkaNumberScreen> createState() => _AngkaNumberScreenState();
}

class _AngkaNumberScreenState extends State<AngkaNumberScreen> {
  late final HurufAudio _audio =
      (widget.audioFactory ?? JustAudioHurufAudio.new)();
  late int _value = widget.value;
  AngkaNumberCard? _card;
  bool _failed = false;

  final _canvasKey = GlobalKey<TracingCanvasState>();
  LetterTraceSession? _session;
  String _hint = AppStrings.angkaTraceStart;
  bool _hintWarn = false;

  AngkaCubit get _cubit => context.read<AngkaCubit>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _audio.dispose();
    super.dispose();
  }

  AngkaManifestNumber? get _manifestNumber =>
      _cubit.state.numbers.where((n) => n.value == _value).firstOrNull;

  bool get _canTrace {
    final n = _manifestNumber;
    return n != null && _cubit.state.canTrace(n) && _card?.tebalkan != null;
  }

  Future<void> _load() async {
    setState(() {
      _card = null;
      _failed = false;
      _session = null;
    });
    try {
      final card = await _cubit.number(_value);
      if (!mounted) return;
      setState(() {
        _card = card;
        _session = _buildSession(card.tebalkan);
        _hint = AppStrings.angkaTraceStart;
        _hintWarn = false;
      });
    } on AngkaLockedException {
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  LetterTraceSession? _buildSession(AngkaTebalkan? t) {
    if (t == null) return null;
    List<GuideStroke> guide(List<HurufStroke> strokes) => [
      for (final s in strokes)
        if (isValidTracePath(s.path))
          GuideStroke(
            order: s.order,
            label: s.label,
            path: parseTracePath(s.path),
          ),
    ];
    final thresholds = TracingThresholds.forTolerance(
      t.tolerance,
      acceptMirror: t.mirrorOk,
      enforceDirection: t.enforceDirection,
    );
    if (t.parts.length == 2) {
      return LetterTraceSession(
        upper: guide(t.parts[0].$2),
        lower: guide(t.parts[1].$2),
        lowerRequired: true,
        thresholds: thresholds,
      );
    }
    final strokes = guide(t.strokes);
    if (strokes.isEmpty) return null;
    return LetterTraceSession(upper: strokes, thresholds: thresholds);
  }

  /// The neighbouring number in the grid.
  AngkaManifestNumber? _neighbour(int delta) {
    final numbers = _cubit.state.numbers;
    final i = numbers.indexWhere((n) => n.value == _value);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= numbers.length) return null;
    return numbers[j];
  }

  void _go(int delta) {
    final n = _neighbour(delta);
    if (n == null) return;
    if (n.locked) {
      openAngkaPaywall(context);
      return;
    }
    _value = n.value;
    _load();
  }

  // ─── Tebalkan ──────────────────────────────────────────────────────────

  void _setHint(String text, {bool warn = false}) => setState(() {
    _hint = text;
    _hintWarn = warn;
  });

  void _onTrace(TraceEvent e) {
    final session = _session;
    final t = _card?.tebalkan;
    if (session == null || t == null) return;
    switch (e) {
      case TraceEvent.strokePassed:
        final reversed = session.lastResult?.reversed ?? false;
        _setHint(
          reversed ? t.wrongDirection : AppStrings.angkaTraceGood,
          warn: reversed,
        );
      case TraceEvent.caseDone:
        _setHint(AppStrings.angkaTraceNextDigit(t.parts.last.$1));
      case TraceEvent.strokeFailed:
        _setHint(AppStrings.angkaTraceStart);
      case TraceEvent.needsHelp:
        _setHint(AppStrings.angkaTraceStart);
        _canvasKey.currentState?.playDemo();
      case TraceEvent.letterDone:
        _finished();
      case TraceEvent.ignored:
        break;
    }
  }

  void _finished() {
    final card = _card!;
    final t = card.tebalkan!;
    final digits = t.parts.isEmpty
        ? [card.value]
        : [for (final p in t.parts) p.$1];
    for (final d in digits) {
      unawaited(_cubit.completeTracing(d));
    }
    _setHint(AppStrings.angkaTraceDone(card.value));
    final next = _neighbour(1);
    final body = (t.body.isEmpty ? AppStrings.angkaTraceBodyDefault : t.body)
        .replaceAll('{n}', '${card.value}')
        .replaceAll('{next}', '${next?.value ?? card.value}');
    LearningFeedbackDialog.show(
      context,
      LearningFeedbackDialog(
        kind: LearningFeedbackKind.success,
        title: t.title.isEmpty ? AppStrings.angkaTraceTitleDefault : t.title,
        subtitle: body,
        primary: next != null
            ? FeedbackAction(AppStrings.angkaNext, () {
                Navigator.of(context, rootNavigator: true).pop();
                _go(1);
              })
            : FeedbackAction(AppStrings.angkaBackToMenu, () {
                Navigator.of(context, rootNavigator: true).pop();
                Navigator.of(context).maybePop();
              }),
        secondary: FeedbackAction(AppStrings.angkaTraceAgain, () {
          Navigator.of(context, rootNavigator: true).pop();
          _restart();
        }),
      ),
    );
  }

  void _restart() {
    _session?.restart();
    _canvasKey.currentState?.refresh();
    _setHint(AppStrings.angkaTraceStart);
  }

  void _done() {
    final session = _session;
    if (session == null) return;
    if (session.letterComplete) {
      _finished();
    } else {
      _showNotYet();
    }
  }

  /// Selesai was pressed before every line was traced: say so gently and
  /// offer to keep going or to watch the example, as Tebalkan huruf does.
  void _showNotYet() {
    _setHint(AppStrings.angkaTraceKeepGoing);
    LearningFeedbackDialog.show(
      context,
      LearningFeedbackDialog(
        kind: LearningFeedbackKind.retry,
        title: AppStrings.angkaTraceRetryTitle,
        subtitle: AppStrings.angkaTraceKeepGoing,
        hint: AppStrings.angkaTraceRetryHint,
        primary: FeedbackAction(AppStrings.angkaTraceContinue, () {
          Navigator.of(context, rootNavigator: true).pop();
        }),
        secondary: FeedbackAction(AppStrings.hurufShowExample, () {
          Navigator.of(context, rootNavigator: true).pop();
          _canvasKey.currentState?.playDemo();
        }),
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final next = _neighbour(1);
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AngkaCubit, AngkaState>(
          builder: (context, state) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Row(
                children: [
                  AngkaSquareButton(
                    icon: Icons.chevron_left_rounded,
                    label: 'Kembali',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      AppStrings.angkaNumberTitle(_value),
                      style: AppTextStyles.displayLarge,
                    ),
                  ),
                  if (next != null)
                    Semantics(
                      button: true,
                      label: '${AppStrings.angkaNext}: ${next.value}',
                      excludeSemantics: true,
                      child: Material(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const ValueKey('angka-number-next'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _go(1),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  '${next.value}',
                                  style: AppTextStyles.heading.copyWith(
                                    fontSize: 16,
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (_failed)
                ErrorRetryView(
                  message: AppStrings.angkaLoadError,
                  onRetry: _load,
                  onClose: () => Navigator.of(context).maybePop(),
                  closeLabel: AppStrings.angkaBackToMenu,
                )
              else if (card == null)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.ctaRust),
                  ),
                )
              else ...[
                _numeral(card),
                const SizedBox(height: 14),
                if (_canTrace && _session != null)
                  _tracing(card)
                else
                  _unavailable(state),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The numeral, "Dengar bunyi" and the word.
  Widget _numeral(AngkaNumberCard card) {
    final (fg, edge) = AngkaColors.numeral(card.value);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border(bottom: BorderSide(color: edge, width: 6)),
      ),
      child: Row(
        children: [
          Semantics(
            label: 'Angka ${card.value}, ${card.name}',
            excludeSemantics: true,
            child: Text(
              '${card.value}',
              style: AppTextStyles.displayLarge.copyWith(
                fontSize: 80,
                height: 1.05,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  key: const ValueKey('angka-number-sound'),
                  avatar: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text(AppStrings.angkaListenSound),
                  onPressed: () => _audio.play(card.audioUrl),
                ),
                ActionChip(
                  label: Text(card.name),
                  onPressed: () => _audio.play(card.audioUrl),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tracing(AngkaNumberCard card) {
    final session = _session!;
    final t = card.tebalkan!;
    final current = t.parts.length == 2
        ? t.parts[session.currentCase == LetterCase.upper ? 0 : 1].$1
        : card.value;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.angkaTraceTitle(current),
            style: AppTextStyles.heading.copyWith(fontSize: 18),
          ),
          Text(
            AppStrings.angkaTraceSubtitle,
            style: AppTextStyles.caption.copyWith(color: AppColors.textMedium),
          ),
          const SizedBox(height: 12),
          TracingCanvas(key: _canvasKey, session: session, onEvent: _onTrace),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('angka-trace-hint'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _hintWarn
                  ? const Color(0xFFFDEBDD)
                  : const Color(0xFFEAF4EC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _hint,
              style: AppTextStyles.body.copyWith(
                color: _hintWarn
                    ? const Color(0xFF9A4410)
                    : const Color(0xFF1C6E45),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('angka-trace-reset'),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text(AppStrings.angkaTraceReset),
                  onPressed: _restart,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('angka-trace-done'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ctaRust,
                  ),
                  onPressed: _done,
                  child: const Text(AppStrings.angkaTraceFinish),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Why this digit has no Tebalkan: the child is too young, or the digit
  /// has no guide yet.
  Widget _unavailable(AngkaState state) {
    final n = _manifestNumber;
    final gated = n != null && n.tracingMinAge != null && !state.canTrace(n);
    final note = !gated
        ? AppStrings.angkaTebalkanUnavailable
        : AppStrings.angkaTebalkanAgeNote;
    return Container(
      key: const ValueKey('angka-trace-unavailable'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.angkaTebalkanCardTitle,
            style: AppTextStyles.heading.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            note,
            style: AppTextStyles.body.copyWith(color: AppColors.textMedium),
          ),
        ],
      ),
    );
  }
}
