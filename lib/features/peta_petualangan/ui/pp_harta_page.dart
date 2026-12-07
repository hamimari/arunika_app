import 'package:arunika_app/constants/app_colors.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../bloc/play_cubit.dart';
import '../data/pp_family.dart';
import 'pp_bagikan_page.dart';
import 'pp_buat_hunt_page.dart';
import 'pp_navigation.dart';
import 'pp_theme.dart';

/// The treasure was found (design p04). A child's screen: no paywall.
class PpHartaPage extends StatefulWidget {
  final PlayResult result;
  final PpFamily family;

  /// Null for a received hunt, which cannot be changed or re-shared (R5.8).
  final String? mapId;
  final String? huntId;
  final VoidCallback onReplay;

  const PpHartaPage({
    super.key,
    required this.result,
    required this.family,
    this.mapId,
    this.huntId,
    required this.onReplay,
  });

  @override
  State<PpHartaPage> createState() => _PpHartaPageState();
}

class _PpHartaPageState extends State<PpHartaPage> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    _confetti.play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final family = widget.family;
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar(result.title),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(
                Icons.inventory_2_rounded,
                size: 96,
                color: PpColors.primary,
                semanticLabel: 'Peti harta',
              ),
              Text(
                'Harta karun ketemu!',
                textAlign: TextAlign.center,
                style: ppText(24, weight: FontWeight.w700),
              ),
              Text(
                '${family.nickname} menemukan ${result.clues} petunjuk dalam ${result.minutes} menit',
                textAlign: TextAlign.center,
                style: ppText(14, color: AppColors.textMedium),
              ),
              const SizedBox(height: 16),
              PpCard(
                color: PpColors.tint,
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      size: 56,
                      color: PpColors.ink,
                      semanticLabel: 'Stiker',
                    ),
                    Text(
                      'Stiker Pemburu Harta',
                      style: ppText(15, weight: FontWeight.w700),
                    ),
                    Text(
                      'Masuk ke koleksi harta · harta ke-${result.trophyNumber}',
                      textAlign: TextAlign.center,
                      style: ppText(12, color: PpColors.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.mapId != null) ...[
                PpButton(
                  label:
                      'Gantian: ${family.nickname} sembunyikan untuk ${family.parentLabel}',
                  onPressed: () => ppPush(
                    context,
                    'pp-buat-hunt',
                    PpBuatHuntPage(mapId: widget.mapId!, roleSwap: true),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              PpOutlineButton(label: 'Main lagi', onPressed: widget.onReplay),
              const SizedBox(height: 10),
              if (widget.huntId != null)
                PpSharingButton(
                  huntId: widget.huntId!,
                  label: 'Ajak teman main',
                ),
            ],
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 12,
          ),
        ],
      ),
    );
  }
}
