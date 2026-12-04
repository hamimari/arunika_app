import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';

/// Letters needed for the next "Penjelajah Kata" sticker.
int lettersToSticker(int letters) => 10 - (letters % 10);

/// "Kata-kata dari rumah …": the child's own words by letter.
class KamusScreen extends StatefulWidget {
  final BhSession session;
  final String? letter;

  const KamusScreen({super.key, required this.session, this.letter});

  @override
  State<KamusScreen> createState() => _KamusScreenState();
}

class _KamusScreenState extends State<KamusScreen> {
  List<BhKamusEntry>? _entries;
  late String? _letter = widget.letter;

  BhSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.repository.kamus(s.childId).then((e) {
      if (mounted) setState(() => _entries = e);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    if (entries == null) {
      return const BhPage(
        title: 'Kamus Rumahku',
        children: [Center(child: CircularProgressIndicator())],
      );
    }
    final counts = <String, int>{};
    for (final e in entries) {
      counts[e.letter] = (counts[e.letter] ?? 0) + 1;
    }
    final selected = _letter ?? (entries.isEmpty ? 'A' : entries.first.letter);
    final page = entries.where((e) => e.letter == selected).toList();
    return BhPage(
      title: 'Kamus Rumahku',
      subtitle: 'Kata-kata dari rumah ${s.childName}',
      children: [
        Text(
          '${counts.length} / 26 huruf punya kata · ${entries.length} benda',
        ),
        Text(
          '${lettersToSticker(counts.length)} huruf lagi: stiker Penjelajah Kata',
          style: bhMuted(),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 6,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var c = 65; c <= 90; c++)
              _cell(String.fromCharCode(c), counts, selected),
          ],
        ),
        const SizedBox(height: 16),
        Text('Halaman $selected', style: AppTextStyles.heading),
        if (page.isEmpty) Text('Belum ada kata.', style: bhMuted()),
        for (final e in page)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                leading: BhPicture(
                  photoPath: e.photoPath,
                  word: s.pack.byId(e.wordId),
                  letter: e.letter,
                  size: 56,
                ),
                title: Text(e.word),
                subtitle: Text(
                  e.english.isEmpty || !s.bilingual
                      ? e.syllables.join('-')
                      : '${e.syllables.join('-')} · ${e.english}',
                ),
                trailing: IconButton(
                  tooltip: 'Putar ${e.word}',
                  icon: const Icon(Icons.volume_up_rounded),
                  onPressed: () =>
                      s.audio.play(s.pack.byId(e.wordId)?.wordAudio ?? ''),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _cell(String l, Map<String, int> counts, String selected) {
    final n = counts[l] ?? 0;
    return Semantics(
      button: true,
      label: 'Halaman $l, ${n == 0 ? 'belum ada kata' : '$n kata'}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('bh-kamus-$l'),
        onTap: () => setState(() => _letter = l),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: n > 0 ? HurufColors.mint : AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: l == selected
                ? Border.all(color: AppColors.ctaRust, width: 2)
                : null,
          ),
          child: FittedBox(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l, style: AppTextStyles.heading),
                Text(n == 0 ? 'belum' : '$n', style: bhMuted()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
