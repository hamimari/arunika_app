import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:arunika_app/presentation/screens/arscanner/ar_core_screen.dart';
import 'package:arunika_app/core/media/media_cache.dart';

// Palette of the "Kartu Koleksi" design.
const _ink = Color(0xFF231A14);
const _inkSoft = Color(0xFF6E625A);
const _sparkle = Color(0xFFF5B82E);
const _imageBorder = Color(0xFFF6D2AE);
const _soundPill = Color(0xFFE3ECFA);
const _soundInk = Color(0xFF2E4A72);
const _factBg = Color(0xFFFFF4E3);
const _factBorder = Color(0xFFF2BE73);
const _factTitle = Color(0xFF6B2C10);
const _pawOrange = Color(0xFFF4A261);
const _pawBlue = Color(0xFF9CC3EC);
const _pawBrown = Color(0xFF6B3A1E);

class ArCardDetailScreen extends StatefulWidget {
  final ArCardResponse card;
  const ArCardDetailScreen({super.key, required this.card});

  @override
  State<ArCardDetailScreen> createState() => _ArCardDetailScreenState();
}

class _ArCardDetailScreenState extends State<ArCardDetailScreen> {
  late final AudioPlayer _audioPlayer;
  StreamSubscription<PlayerState>? _playerSubscription;
  bool _isPlaying = false;

  bool get _hasAudio => (widget.card.audioUrl ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _playerSubscription = _audioPlayer.playerStateStream.listen((state) {
      if (mounted) {
        // Explicitly check processingState so the button snaps back to idle
        // when playback ends naturally (completed), not just when stopped.
        final isNowPlaying =
            state.playing && state.processingState != ProcessingState.completed;
        setState(() => _isPlaying = isNowPlaying);
      }
    });
  }

  @override
  void dispose() {
    _playerSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Color _parseBgColor(String? hex) {
    try {
      final h = (hex ?? '').replaceAll('#', '');
      if (h.length == 6) return Color(int.parse('FF$h', radix: 16));
    } catch (_) {}
    return const Color(0xFFFFF3E0);
  }

  Future<void> _toggleAudio() async {
    if (!_hasAudio) return;
    try {
      if (_isPlaying) {
        await _audioPlayer.stop();
      } else {
        await MediaCache.setAudioUrl(_audioPlayer, widget.card.audioUrl!);
        await _audioPlayer.play();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memutar audio: $e')));
      }
    }
  }

  void _openAr() {
    final card = widget.card;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArCoreSurfacePlaceScreen(
          modelUrl: card.fileUrl ?? '',
          soundUrl: card.audioUrl,
          showScanAgain: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final title = card.title ?? 'Kartu AR';
    final category = card.resolvedCategoryName;
    final fact = card.funFact.isNotEmpty ? card.funFact : card.description;

    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        child: Column(
          children: [
            _Header(category: category),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TitleBlock(
                        title: title,
                        hasAudio: _hasAudio,
                        isPlaying: _isPlaying,
                        onSoundTap: _toggleAudio,
                      ),
                      const SizedBox(height: 20),
                      _CardImage(
                        card: card,
                        bgColor: _parseBgColor(card.bgColor),
                      ),
                      const SizedBox(height: 28),
                      _FunFactBox(fact: fact),
                      const SizedBox(height: 18),
                      const _PawRow(),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _ArButton(onTap: _openAr),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Header: back button + "Kartu Koleksi" / category ────────────────────────

class _Header extends StatelessWidget {
  final String category;
  const _Header({required this.category});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          _CircleButton(
            icon: Icons.arrow_back_ios_new_rounded,
            semanticLabel: 'Kembali',
            onTap: () => Navigator.pop(context),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Kartu Koleksi',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                    height: 1.3,
                  ),
                ),
                if (category.isNotEmpty)
                  Text(
                    category,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: _inkSoft,
                      height: 1.3,
                    ),
                  ),
              ],
            ),
          ),
          // Mirrors the back button so the title stays centred.
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  const _CircleButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: AppColors.white,
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 18, color: _ink),
          ),
        ),
      ),
    );
  }
}

// ── "Kenalan yuk dengan…", big name, sound pill, sparkles ──────────────────

class _TitleBlock extends StatelessWidget {
  final String title;
  final bool hasAudio;
  final bool isPlaying;
  final VoidCallback onSoundTap;

  const _TitleBlock({
    required this.title,
    required this.hasAudio,
    required this.isPlaying,
    required this.onSoundTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(left: 6, top: 4, child: _Sparkle(size: 24)),
        const Positioned(left: 30, top: 32, child: _Sparkle(size: 13)),
        const Positioned(right: 6, top: 0, child: _Sparkle(size: 26)),
        const Positioned(right: 36, top: 34, child: _Sparkle(size: 12)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 44),
          child: Column(
            children: [
              Text(
                'Kenalan yuk dengan...',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: _inkSoft,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  height: 1.15,
                ),
              ),
              if (hasAudio) ...[
                const SizedBox(height: 10),
                _SoundPill(
                  label: title,
                  isPlaying: isPlaying,
                  onTap: onSoundTap,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SoundPill extends StatelessWidget {
  final String label;
  final bool isPlaying;
  final VoidCallback onTap;

  const _SoundPill({
    required this.label,
    required this.isPlaying,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isPlaying ? 'Hentikan suara' : 'Putar suara',
      child: Material(
        color: _soundPill,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPlaying ? Icons.stop_rounded : Icons.volume_up_outlined,
                  size: 18,
                  color: _soundInk,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _soundInk,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  final double size;
  const _Sparkle({required this.size});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        '✦',
        style: TextStyle(fontSize: size, color: _sparkle, height: 1),
      ),
    );
  }
}

// ── Card picture ────────────────────────────────────────────────────────────

class _CardImage extends StatelessWidget {
  final ArCardResponse card;
  final Color bgColor;

  const _CardImage({required this.card, required this.bgColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _imageBorder,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: AspectRatio(
          aspectRatio: 1,
          child: ColoredBox(
            color: bgColor,
            child: card.imageUrl.isNotEmpty
                ? Image(
                    image: MediaCache.image(card.imageUrl),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _ImagePlaceholder(card: card),
                  )
                : _ImagePlaceholder(card: card),
          ),
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  final ArCardResponse card;
  const _ImagePlaceholder({required this.card});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(card.resolvedEmoji, style: const TextStyle(fontSize: 80)),
    );
  }
}

// ── "Fakta Seru!" box with the heart badge ─────────────────────────────────

class _FunFactBox extends StatelessWidget {
  final String fact;
  const _FunFactBox({required this.fact});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: BoxDecoration(
            color: _factBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _factBorder, width: 2.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 34),
                child: Text(
                  'Fakta Seru!',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _factTitle,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                fact.isNotEmpty
                    ? fact
                    : 'Deskripsi belum tersedia untuk kartu ini.',
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: _ink,
                  height: 1.65,
                ),
              ),
            ],
          ),
        ),
        const Positioned(
          left: -10,
          top: -22,
          child: ExcludeSemantics(
            child: Text('☀️', style: TextStyle(fontSize: 40, height: 1)),
          ),
        ),
      ],
    );
  }
}

// ── Decorative paw / snowflake strip ───────────────────────────────────────

class _PawRow extends StatelessWidget {
  const _PawRow();

  @override
  Widget build(BuildContext context) {
    const items = <(IconData, Color, double)>[
      (Icons.pets, _pawOrange, 18),
      (Icons.ac_unit, _pawBlue, 18),
      (Icons.pets, _pawBlue, 14),
      (Icons.ac_unit, _pawBlue, 22),
      (Icons.pets, _pawOrange, 18),
      (Icons.ac_unit, _pawBlue, 18),
      (Icons.pets, _pawBrown, 20),
    ];
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final (icon, color, size) in items)
            Icon(icon, color: color, size: size),
        ],
      ),
    );
  }
}

// ── Bottom CTA ──────────────────────────────────────────────────────────────

class _ArButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ArButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.view_in_ar_outlined, size: 22),
        label: Text(
          'Hidupkan dengan AR',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.ctaRust,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}
