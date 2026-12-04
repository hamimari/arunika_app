import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/bloc/check_bloc.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/features/berburu_huruf/ui/spell_view.dart';
import 'package:arunika_app/features/berburu_huruf/ui/susun_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The verdict screens: Benar, Bukan itu, "Ini apa?", unsafe and not found.
class ResultView extends StatefulWidget {
  final BhSession session;
  final BhHunt hunt;
  final CheckState state;

  const ResultView({
    super.key,
    required this.session,
    required this.hunt,
    required this.state,
  });

  @override
  State<ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends State<ResultView> {
  bool _saved = false;
  bool _reported = false;

  BhSession get s => widget.session;
  String get target => widget.hunt.letter;

  /// "Cari lagi" returns to the mission, where the quota is checked again.
  void _again() => Navigator.of(context).maybePop();

  Future<void> _save(BhWord word) async {
    setState(() => _saved = true);
    await s.repository.saveToKamus(
      s.childId,
      word,
      photoPath: widget.state.photoPath,
    );
  }

  Future<void> _report() async {
    final id = widget.state.checkId;
    if (id == null) return;
    setState(() => _reported = true);
    await s.repository.report(s.childId, id, null);
  }

  Future<void> _susun(BhWord word) async {
    if (!s.quota.premium) return s.openPaywall(context);
    await Navigator.of(context).push(
      bhRoute(
        'bh-susun',
        SusunScreen(
          session: s,
          word: word,
          onBuilt: () => s.repository.recordCheck(
            s.childId,
            id: widget.state.checkId!,
            huntId: widget.hunt.id,
            source: widget.state.source,
            wordId: word.id,
            built: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.state.word;
    return switch (widget.state.status) {
      CheckStatus.picking => _picker(context),
      CheckStatus.right => _right(word!),
      CheckStatus.otherLetter => _otherLetter(word!),
      CheckStatus.unsafe => _unsafe(),
      _ => _failed(context),
    };
  }

  Widget _picker(BuildContext context) => BhPage(
    title: 'Ini apa?',
    subtitle: 'Pilih gambar yang sama dengan bendamu',
    children: [
      for (final w in widget.state.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
              key: ValueKey('bh-pick-${w.id}'),
              leading: BhPicture(word: w, size: 56),
              title: Text(w.title, style: AppTextStyles.heading),
              onTap: () => context.read<CheckBloc>().add(WordPicked(w)),
            ),
          ),
        ),
      TextButton(
        onPressed: () => context.read<CheckBloc>().add(const WordPicked(null)),
        child: const Text('Bukan semuanya'),
      ),
    ],
  );

  Widget _right(BhWord word) => BhPage(
    title: 'Benar! Huruf $target',
    children: [
      Center(
        child: BhPicture(
          photoPath: widget.state.photoPath,
          word: word,
          size: 160,
        ),
      ),
      const SizedBox(height: 14),
      SpellView(word: word, audio: s.audio, bilingual: s.bilingual),
      const SizedBox(height: 14),
      Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        child: ListTile(
          title: const Text('Level 3'),
          subtitle: const Text('Sekarang susun sendiri hurufnya'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _susun(word),
        ),
      ),
      const SizedBox(height: 14),
      BhButton('Cari lagi', onPressed: _again),
      const SizedBox(height: 8),
      BhButton(
        _saved ? 'Tersimpan di Kamus ✓' : 'Simpan ke Kamus Rumahku',
        primary: false,
        onPressed: _saved ? null : () => _save(word),
      ),
    ],
  );

  Widget _otherLetter(BhWord word) {
    final suggestions = s.pack.forLetter(target).take(3).toList();
    return BhPage(
      title: 'Hmm, ini ${word.word}!',
      subtitle:
          '${word.title} dimulai dengan huruf ${word.letter}, bukan $target.',
      children: [
        Center(
          child: BhPicture(
            photoPath: widget.state.photoPath,
            word: word,
            size: 160,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text.rich(
            TextSpan(
              style: AppTextStyles.displayLarge,
              children: [
                TextSpan(
                  text: word.word.substring(0, 1),
                  style: const TextStyle(color: AppColors.ctaRust),
                ),
                TextSpan(text: word.word.substring(1)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        BhButton(
          _saved
              ? 'Tersimpan di halaman ${word.letter} ✓'
              : 'Simpan ${word.word} ke halaman ${word.letter}',
          primary: false,
          onPressed: _saved ? null : () => _save(word),
        ),
        Center(
          child: Text(
            'Tetap dapat kata baru untuk Kamus Rumahku',
            style: bhMuted(),
          ),
        ),
        const SizedBox(height: 16),
        Text('Untuk huruf $target, coba cari:'),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final w in suggestions)
              Expanded(
                child: Column(
                  children: [
                    BhPicture(word: w),
                    Text(w.word, style: bhMuted()),
                  ],
                ),
              ),
          ],
        ),
        TextButton(
          onPressed: _reported ? null : _report,
          child: Text(
            _reported
                ? 'Terima kasih sudah memberi tahu'
                : 'Bukan ${word.word}? Beri tahu kami',
          ),
        ),
        BhButton('Cari benda huruf $target lagi', onPressed: _again),
      ],
    );
  }

  // No star, no spelling, no photo kept.
  Widget _unsafe() => BhPage(
    title: 'Hati-hati!',
    children: [
      const BhCard(
        color: AppColors.discountRedSoft,
        child: Text(
          'Jangan dipegang ya. Minta Ayah atau Ibu untuk membantumu.',
          style: TextStyle(fontSize: 18),
        ),
      ),
      const SizedBox(height: 16),
      BhButton('Cari benda lain', onPressed: _again),
    ],
  );

  Widget _failed(BuildContext context) => BhPage(
    title: 'Belum ketemu',
    subtitle: 'Coba foto lagi, lebih dekat dan terang.',
    children: [
      BhButton(
        'Foto lagi',
        onPressed: () => context.read<CheckBloc>().add(const CheckRetried()),
      ),
      const SizedBox(height: 8),
      BhButton('Kembali ke misi', primary: false, onPressed: _again),
    ],
  );
}
