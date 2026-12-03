import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:arunika_app/presentation/screens/nature/nature_audio.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_safety_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The answer screen.
///
/// The order on screen is the order it is meant to be taken in: the safety
/// banner, then the name, then the facts. The warning is also the first thing
/// played, and the rest only follows once it has finished.
class NatureResultScreen extends StatefulWidget {
  final NatureAnswer answer;
  final VoidCallback onAgain;
  final NatureAudio? audio;

  const NatureResultScreen({
    super.key,
    required this.answer,
    required this.onAgain,
    this.audio,
  });

  @override
  State<NatureResultScreen> createState() => _NatureResultScreenState();
}

class _NatureResultScreenState extends State<NatureResultScreen> {
  late final NatureAudio _audio = widget.audio ?? NatureAudio();
  bool _wrongReported = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _readOutLoud());
  }

  Future<void> _readOutLoud() async {
    final answer = widget.answer;
    // The warning first, by itself. Only then the name.
    final warned = await _audio.play(answer.safety.audioUrl);
    if (!mounted) return;
    if (!warned || !answer.safety.needsGrownUp) {
      await _audio.play(answer.nameAudioUrl);
    }
  }

  @override
  void dispose() {
    if (widget.audio == null) _audio.dispose();
    super.dispose();
  }

  /// What to celebrate after a save, in one line a child can read.
  ///
  /// A Kartu Koleksi match is the loudest of them, and it is the one place
  /// the app says "sungguhan!": the child met in the wild something they have
  /// on a card. There is no price and no buy button here, whether or not the
  /// family owns that card.
  String? _celebration(NatureSaveResult result) {
    final card = result.cardMatch;
    if (card != null && card.newFind) {
      return 'Kamu menemukan ${card.title} sungguhan!';
    }
    if (result.newBadges.isNotEmpty) {
      return 'Lencana baru: ${result.newBadges.first.title}!';
    }
    if (result.levelUp != null) {
      return 'Naik ke level ${result.levelUp}!';
    }
    return 'Tersimpan di Jurnal Alam.';
  }

  @override
  Widget build(BuildContext context) {
    final answer = widget.answer;
    final cubit = context.read<NatureCubit>();
    return BlocListener<NatureCubit, NatureState>(
      listenWhen: (before, after) =>
          before.saved != after.saved ||
          before.savedOffline != after.savedOffline,
      listener: (context, state) {
        final saved = state.saved;
        if (saved == null && !state.savedOffline) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('nature-saved-snack'),
            content: Text(
              saved == null
                  ? 'Tersimpan di jurnal. Nanti dikirim kalau ada internet.'
                  : _celebration(saved),
            ),
          ),
        );
      },
      child: _body(context, answer, cubit),
    );
  }

  Widget _body(BuildContext context, NatureAnswer answer, NatureCubit cubit) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NatureSafetyBanner(
                safety: answer.safety,
                onReplay: () => _audio.play(answer.safety.audioUrl),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      answer.name,
                      key: const Key('nature-answer-name'),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.deepBrown,
                      ),
                    ),
                  ),
                  if (answer.nameAudioUrl.isNotEmpty)
                    IconButton(
                      key: const Key('nature-name-replay'),
                      tooltip: 'Dengar nama',
                      onPressed: () => _audio.play(answer.nameAudioUrl),
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              for (final fact in answer.facts)
                _FactTile(fact: fact, onPlay: () => _audio.play(fact.audioUrl)),
              if (answer.talkPrompt.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.categoryBlueBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    answer.talkPrompt,
                    key: const Key('nature-talk-prompt'),
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ],
              if (answer.asksChild) ...[
                const SizedBox(height: 20),
                const Text(
                  'Bukan ini?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final option in answer.options)
                  ListTile(
                    key: Key('nature-option-${option.speciesId}'),
                    title: Text(option.name),
                    leading: const Icon(Icons.eco_rounded),
                    onTap: () => cubit.pickOption(option.speciesId),
                  ),
                TextButton(
                  key: const Key('nature-option-none'),
                  onPressed: () => cubit.pickOption(null),
                  child: const Text('Bukan semuanya'),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  if (answer.canSave)
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('nature-save'),
                        onPressed: () => cubit.saveToJournal(),
                        icon: const Icon(Icons.bookmark_add_rounded),
                        label: const Text('Simpan ke jurnal'),
                      ),
                    ),
                  if (answer.canSave) const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('nature-again'),
                      onPressed: widget.onAgain,
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('Foto lagi'),
                    ),
                  ),
                ],
              ),
              if (!answer.asksChild)
                TextButton(
                  key: const Key('nature-wrong'),
                  onPressed: _wrongReported
                      ? null
                      : () {
                          setState(() => _wrongReported = true);
                          cubit.reportWrong();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Terima kasih, kami periksa lagi.'),
                            ),
                          );
                        },
                  child: Text(_wrongReported ? 'Terima kasih!' : 'Bukan ini'),
                ),
              if (answer.plantNetCredit)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Identifikasi tumbuhan oleh Pl@ntNet',
                    key: Key('nature-plantnet-credit'),
                    style: TextStyle(fontSize: 12, color: AppColors.textMedium),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FactTile extends StatelessWidget {
  final NatureClip fact;
  final VoidCallback onPlay;

  const _FactTile({required this.fact, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 16)),
          Expanded(
            child: Text(fact.text, style: const TextStyle(fontSize: 16)),
          ),
          // No button at all when there is no recording, rather than one that
          // does nothing when a child presses it.
          if (fact.playable)
            IconButton(
              key: Key('nature-fact-play-${fact.text.hashCode}'),
              tooltip: 'Dengar',
              onPressed: onPlay,
              icon: const Icon(Icons.volume_up_rounded, size: 20),
            ),
        ],
      ),
    );
  }
}
