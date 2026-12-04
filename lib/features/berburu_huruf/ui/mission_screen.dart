import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/features/berburu_huruf/ui/camera_screen.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';

/// "Misi hari ini": pick a level, hear the sound, go photograph an object.
class MissionScreen extends StatefulWidget {
  final BhSession session;
  final String letter;

  const MissionScreen({super.key, required this.session, required this.letter});

  @override
  State<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends State<MissionScreen> {
  late String _letter = widget.letter;
  late int _level = s.quota.premium ? s.level : 1;
  bool _busy = false;

  BhSession get s => widget.session;

  Future<void> _selectLevel(int level) async {
    if (level != 1 && !s.quota.premium) {
      await s.openPaywall(context);
      return;
    }
    setState(() => _level = level);
  }

  Future<void> _changeLetter() async {
    final letter = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in s.pack.letters)
                ChoiceChip(
                  label: Text(l),
                  selected: l == _letter,
                  onSelected: (_) => Navigator.of(context).pop(l),
                ),
            ],
          ),
        ),
      ),
    );
    if (letter != null) setState(() => _letter = letter);
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final hunt = await s.repository.startHunt(
        s.childId,
        letter: _letter,
        level: _level,
      );
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(bhRoute('bh-camera', CameraScreen(session: s, hunt: hunt)));
    } on BhPaywallException catch (e) {
      if (e.reason == 'quota') {
        s.quota = const BhQuota(remaining: 0);
      }
      if (mounted) await s.openPaywall(context);
    } on BhUnavailableException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Butuh internet untuk memulai ini.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = s.pack.forLetter(_letter);
    // Level 2 hunts by syllable; the server confirms which one.
    final syllable = words.isNotEmpty && words.first.syllables.isNotEmpty
        ? words.first.syllables.first
        : _letter.toLowerCase();
    final big = _level == 2 ? syllable : _letter;
    return BhPage(
      title: 'Berburu Huruf',
      subtitle: 'Misi hari ini · huruf $_letter',
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (i, label) in const [
              'Bunyi huruf',
              'Suku kata',
              'Susun huruf',
            ].indexed)
              ChoiceChip(
                label: Text('Level ${i + 1} $label'),
                selected: _level == i + 1,
                onSelected: (_) => _selectLevel(i + 1),
              ),
          ],
        ),
        const SizedBox(height: 16),
        BhCard(
          color: HurufColors.mint,
          child: Column(
            children: [
              InkWell(
                onTap: words.isEmpty
                    ? null
                    : () => s.audio.play(words.first.syllablesAudio),
                child: Text(
                  big,
                  style: AppTextStyles.displayLarge.copyWith(
                    fontSize: 72,
                    color: HurufColors.teal,
                  ),
                ),
              ),
              Text('Ketuk huruf untuk dengar', style: bhMuted()),
              const SizedBox(height: 8),
              Text(
                _level == 2
                    ? 'Cari benda yang dimulai dengan suku kata '
                          '${syllable.toUpperCase()}'
                    : 'Cari benda yang dimulai dengan huruf $_letter',
                textAlign: TextAlign.center,
                style: AppTextStyles.heading.copyWith(fontSize: 16),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final w in words.take(3))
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
        const SizedBox(height: 14),
        const BhCard(
          color: AppColors.creamCard,
          child: Text(
            'Jangan pakai benda tajam, panas, atau colokan listrik. Minta '
            'bantuan orang dewasa untuk benda yang tinggi.',
          ),
        ),
        const SizedBox(height: 16),
        BhButton(
          'Foto bendanya',
          icon: Icons.photo_camera_rounded,
          onPressed: _busy ? null : _start,
        ),
        TextButton(
          onPressed: _changeLetter,
          child: Text('Tidak ada benda huruf $_letter? Ganti huruf'),
        ),
      ],
    );
  }
}
