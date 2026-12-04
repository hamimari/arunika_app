import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/bloc/spell.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';

/// "Susun hurufnya": build the found word from shuffled letters.
class SusunScreen extends StatefulWidget {
  final BhSession session;
  final BhWord word;
  final VoidCallback onBuilt;

  /// Fixed tile order for tests.
  final List<String>? tiles;

  const SusunScreen({
    super.key,
    required this.session,
    required this.word,
    required this.onBuilt,
    this.tiles,
  });

  @override
  State<SusunScreen> createState() => _SusunScreenState();
}

class _SusunScreenState extends State<SusunScreen> {
  late SusunPuzzle _puzzle = SusunPuzzle(widget.word.word, tiles: widget.tiles);
  int? _shaking;
  int _shakes = 0;

  void _tap(int i) {
    final next = _puzzle.tap(i);
    setState(() {
      if (next == null) {
        _shaking = i;
        _shakes++;
      } else {
        _shaking = null;
        _puzzle = next;
      }
    });
    if (next != null && next.done) {
      widget.session.audio.play(widget.word.wordAudio);
      widget.onBuilt();
    }
  }

  Widget _tile(String text, Color color, {Color fg = AppColors.textDark}) =>
      Container(
        width: 48,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, style: AppTextStyles.heading.copyWith(color: fg)),
      );

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    return BhPage(
      title: 'Susun hurufnya',
      subtitle: 'Level 3 · benda temuanmu',
      children: [
        Center(child: BhPicture(word: word, size: 140)),
        TextButton.icon(
          onPressed: () => widget.session.audio.play(word.syllablesAudio),
          icon: const Icon(Icons.volume_up_rounded),
          label: Text('Dengar: ${word.syllables.join('-')}'),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            for (var i = 0; i < _puzzle.target.length; i++)
              _tile(
                i < _puzzle.filled ? _puzzle.target[i] : '_',
                HurufColors.mint,
              ),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            _puzzle.done ? 'Hebat! Kamu menyusunnya!' : 'Huruf berikutnya?',
            style: bhMuted(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _puzzle.tiles.length; i++)
              TweenAnimationBuilder<double>(
                key: ValueKey('bh-tile-$i-${_shaking == i ? _shakes : 0}'),
                tween: Tween(begin: _shaking == i ? 1 : 0, end: 0),
                duration: const Duration(milliseconds: 350),
                builder: (_, t, child) => Transform.translate(
                  offset: Offset(8 * t * ((t * 8).floor().isEven ? 1 : -1), 0),
                  child: child,
                ),
                child: Opacity(
                  opacity: _puzzle.used.contains(i) ? 0.25 : 1,
                  child: InkWell(
                    key: ValueKey('bh-letter-$i'),
                    onTap: () => _tap(i),
                    child: _tile(_puzzle.tiles[i], AppColors.white),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        BhButton(
          'Ulangi',
          primary: false,
          onPressed: () => setState(() => _puzzle = _puzzle.reset()),
        ),
      ],
    );
  }
}
