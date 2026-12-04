import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/bloc/spell.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';

/// The word's letter tiles, lit syllable by syllable as "Eja berikutnya" is
/// tapped; after the last syllable comes the whole word.
class SpellView extends StatefulWidget {
  final BhWord word;
  final HurufAudio audio;
  final bool bilingual;

  const SpellView({
    super.key,
    required this.word,
    required this.audio,
    this.bilingual = false,
  });

  @override
  State<SpellView> createState() => _SpellViewState();
}

class _SpellViewState extends State<SpellView> {
  late final List<SpellStep> _steps = spellSteps(widget.word.syllables);

  /// -1 before the first step, [_steps.length] for the whole word.
  int _at = -1;

  void _next() {
    setState(() => _at = _at >= _steps.length ? 0 : _at + 1);
    final w = widget.word;
    // One clip holds all syllables, so it starts with the first step.
    if (_at == 0) widget.audio.play(w.syllablesAudio);
    if (_at == _steps.length) widget.audio.play(w.wordAudio);
  }

  bool _lit(int i) {
    if (_at < 0) return false;
    if (_at >= _steps.length) return true;
    return i >= _steps[_at].start && i < _steps[_at].end;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.word;
    final letters = w.word.replaceAll(' ', '');
    return Column(
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < letters.length; i++)
              Container(
                key: ValueKey('bh-spell-$i${_lit(i) ? '-lit' : ''}'),
                width: 44,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _lit(i) ? HurufColors.teal : AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  letters[i],
                  style: AppTextStyles.heading.copyWith(
                    color: _lit(i) ? AppColors.white : AppColors.textDark,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.bilingual && w.english.isNotEmpty
              ? '${w.syllables.join('-')} · ${w.english}'
              : w.syllables.join('-'),
          style: bhMuted(),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => widget.audio.play(w.wordAudio),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('Dengar'),
            ),
            TextButton(onPressed: _next, child: const Text('Eja berikutnya')),
            TextButton(
              onPressed: () => setState(() => _at = -1),
              child: const Text('Ulang'),
            ),
            if (widget.bilingual && w.englishAudio.isNotEmpty)
              TextButton(
                onPressed: () => widget.audio.play(w.englishAudio),
                child: const Text('English'),
              ),
          ],
        ),
      ],
    );
  }
}
