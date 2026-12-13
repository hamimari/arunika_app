import 'dart:async';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:arunika_app/data/models/response/dongeng_page.dart';
import 'package:arunika_app/data/models/response/dongeng_response.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_event.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_state.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/page_curl/page_curl.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/page_curl/page_turn_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:arunika_app/core/media/media_cache.dart';

// Palette of the reader design.
const _ink = Color(0xFF231A14);
const _inkSoft = Color(0xFF6E625A);
const _audioPill = Color(0xFFEFE5FA);
const _audioInk = Color(0xFF5B2A86);
const _trackIdle = Color(0xFFEDE3D8);
const _disabledIcon = Color(0xFFB9B0A8);

class DongengDetailScreen extends StatefulWidget {
  final DongengResponse dongeng;

  /// Replaced in tests; the screen otherwise makes and loads its own player.
  final AudioPlayer? audioPlayer;
  final LoadAudio? loadAudio;

  const DongengDetailScreen({
    super.key,
    required this.dongeng,
    this.audioPlayer,
    this.loadAudio,
  });

  @override
  State<DongengDetailScreen> createState() => _DongengDetailScreenState();
}

class _DongengDetailScreenState extends State<DongengDetailScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: BlocBuilder<DongengDetailBloc, DongengDetailState>(
        builder: (context, state) {
          if (state.pages.isNotEmpty) {
            return _PageReaderView(
              state: state,
              dongeng: widget.dongeng,
              audioPlayer: widget.audioPlayer,
              loadAudio: widget.loadAudio,
            );
          }
          return _NoContentView(dongeng: widget.dongeng);
        },
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Landscape page reader: picture on the left, text panel on the right
// ══════════════════════════════════════════════════════════════════════════════

class _PageReaderView extends StatefulWidget {
  final DongengDetailState state;
  final DongengResponse dongeng;
  final AudioPlayer? audioPlayer;
  final LoadAudio? loadAudio;

  const _PageReaderView({
    required this.state,
    required this.dongeng,
    this.audioPlayer,
    this.loadAudio,
  });

  @override
  State<_PageReaderView> createState() => _PageReaderViewState();
}

class _PageReaderViewState extends State<_PageReaderView> {
  bool _showText = true;
  final _curlKey = GlobalKey<PageCurlState>();

  // How long the picture stays after its narration ends, before turning.
  static const _autoTurnDelay = Duration(milliseconds: 800);

  late final AudioPlayer _audioPlayer = widget.audioPlayer ?? AudioPlayer();
  StreamSubscription<PlayerState>? _playerStateSub;
  bool _isPlaying = false;
  // URL currently loaded in the player, so "Putar suara" after a pause
  // resumes instead of restarting.
  String? _loadedAudioUrl;
  // True from "play" until that narration ends or is interrupted, so one
  // ending turns at most one page.
  bool _narrating = false;
  Timer? _autoTurn;
  // Page that was turned to automatically and should start reading itself.
  int? _autoPlayIndex;
  // Null until read from the device; the speed button waits for it, so a
  // stored level can't overwrite a tap.
  NarrationSpeed? _speed;
  late final Future<void> _speedLoaded = _loadSpeed();

  @override
  void initState() {
    super.initState();
    _speedLoaded; // start reading now, not at the first play
    _playerStateSub = _audioPlayer.playerStateStream.listen((ps) {
      final playing =
          ps.playing && ps.processingState != ProcessingState.completed;
      if (mounted && playing != _isPlaying) {
        setState(() => _isPlaying = playing);
      }
      if (mounted &&
          _narrating &&
          ps.processingState == ProcessingState.completed) {
        _narrating = false;
        _autoTurn = Timer(_autoTurnDelay, _turnAutomatically);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheNeighbours();
  }

  @override
  void didUpdateWidget(_PageReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.currentPageIndex != widget.state.currentPageIndex) {
      final readOn = _autoPlayIndex == widget.state.currentPageIndex;
      _autoPlayIndex = null;
      _autoTurn?.cancel();
      _narrating = false;
      final stopped = _audioPlayer.stop();
      _loadedAudioUrl = null;
      setState(() => _isPlaying = false);
      _precacheNeighbours();
      final audioUrl = widget.state.currentPage?.audioUrl ?? '';
      if (readOn && audioUrl.isNotEmpty) {
        stopped.then((_) {
          if (mounted) _playAudio(audioUrl);
        });
      }
    }
  }

  // So the page revealed under a curl is already drawn, not a spinner.
  void _precacheNeighbours() {
    final pages = widget.state.pages;
    final i = widget.state.currentPageIndex;
    for (final n in [i - 1, i + 1]) {
      if (n < 0 || n >= pages.length) continue;
      precacheImage(
        MediaCache.image(pages[n].imageUrl),
        context,
        onError: (_, __) {}, // the page shows its own error when reached
      );
    }
  }

  @override
  void dispose() {
    _autoTurn?.cancel();
    _playerStateSub?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadSpeed() async {
    var speed = NarrationSpeed.sedang;
    try {
      speed = await NarrationSpeedStore.load();
    } catch (e) {
      AppLogger.warning('Narration speed not read', name: 'Dongeng', error: e);
    }
    if (mounted) setState(() => _speed = speed);
  }

  Future<void> _cycleSpeed() async {
    final speed = _speed!.next;
    setState(() => _speed = speed);
    await _audioPlayer.setSpeed(speed.rate);
    await NarrationSpeedStore.save(speed);
  }

  Future<void> _toggleAudio(String audioUrl) async {
    _autoTurn?.cancel();
    if (_isPlaying) {
      _narrating = false;
      await _audioPlayer.pause();
      return;
    }
    await _playAudio(audioUrl);
  }

  Future<void> _playAudio(String audioUrl) async {
    final page = widget.state.currentPageIndex;
    // The reader may have moved on while the file was loading.
    bool left() => !mounted || widget.state.currentPageIndex != page;
    try {
      if (_loadedAudioUrl != audioUrl) {
        final load = widget.loadAudio ?? MediaCache.setAudioUrl;
        await load(_audioPlayer, audioUrl);
        if (left()) return;
        _loadedAudioUrl = audioUrl;
      } else if (_audioPlayer.processingState == ProcessingState.completed) {
        await _audioPlayer.seek(Duration.zero);
      }
      await _speedLoaded;
      if (left()) return;
      await _audioPlayer.setSpeed(_speed!.rate);
      _narrating = true;
      await _audioPlayer.play();
    } catch (_) {
      if (left()) return;
      _narrating = false;
      _loadedAudioUrl = null;
      setState(() => _isPlaying = false);
    }
  }

  void _turnAutomatically() {
    if (!mounted || widget.state.isLastPage) return;
    _autoPlayIndex = widget.state.currentPageIndex + 1;
    // Refused while the child is dragging the page; leave it to them then.
    if (!_turn(TurnDirection.forward)) _autoPlayIndex = null;
  }

  bool _turn(TurnDirection d) => _curlKey.currentState?.turn(d) ?? false;

  void _toggleText() => setState(() => _showText = !_showText);

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final page = state.currentPage!;
    final totalPages = state.pages.length;
    final hasAudio = page.audioUrl.isNotEmpty;

    final header = _ReaderHeader(
      title: widget.dongeng.title,
      subtitle: 'Halaman ${state.currentPageIndex + 1} dari $totalPages',
      showText: _showText,
      onToggleText: _toggleText,
    );
    final prevButton = _NavButton(
      icon: Icons.chevron_left_rounded,
      semanticLabel: 'Halaman sebelumnya',
      enabled: !state.isFirstPage,
      filled: false,
      onTap: () => _turn(TurnDirection.backward),
    );
    final nextButton = _NavButton(
      icon: Icons.chevron_right_rounded,
      semanticLabel: 'Halaman berikutnya',
      enabled: !state.isLastPage,
      filled: true,
      onTap: () => _turn(TurnDirection.forward),
    );
    final speed = _speed;
    final speedButton = hasAudio && speed != null
        ? _SpeedButton(speed: speed, onTap: _cycleSpeed)
        : null;
    final controls = _ReaderControls(
      prevButton: prevButton,
      nextButton: nextButton,
      hasAudio: hasAudio,
      isPlaying: _isPlaying,
      onAudio: () => _toggleAudio(page.audioUrl),
    );

    // The same PageCurl (same key) is used in both layouts so the page-turn
    // state survives toggling the text panel.
    final curl = PageCurl(
      key: _curlKey,
      pageCount: totalPages,
      index: state.currentPageIndex,
      pageBuilder: (_, i) => _PageImage(page: state.pages[i]),
      onTurned: (d) => context.read<DongengDetailBloc>().add(
        d == TurnDirection.forward ? NextPage() : PreviousPage(),
      ),
    );

    if (!_showText) {
      // Picture fills the whole screen, edge to edge; header floats at the
      // top, prev/next sit at the far left/right, audio at the bottom.
      return Stack(
        children: [
          Positioned.fill(child: curl),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Stack(
                children: [
                  Positioned(left: 0, top: 0, right: 0, child: header),
                  Align(alignment: Alignment.centerLeft, child: prevButton),
                  Align(alignment: Alignment.centerRight, child: nextButton),
                  if (hasAudio)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 200,
                            child: _AudioButton(
                              isPlaying: _isPlaying,
                              onTap: () => _toggleAudio(page.audioUrl),
                            ),
                          ),
                          if (speedButton != null) ...[
                            const SizedBox(width: 10),
                            speedButton,
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: curl,
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final panelWidth = (constraints.maxWidth * 0.38)
                .clamp(260.0, 380.0)
                .toDouble();
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: picture),
                const SizedBox(width: 16),
                SizedBox(
                  width: panelWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: 10),
                      Expanded(child: _TextCard(page: page)),
                      const SizedBox(height: 12),
                      // The speed button sits with the progress bar: the
                      // header and controls rows have no width left for it.
                      Row(
                        children: [
                          Expanded(
                            child: _PageProgress(
                              current: state.currentPageIndex,
                              total: totalPages,
                            ),
                          ),
                          if (speedButton != null) ...[
                            const SizedBox(width: 10),
                            speedButton,
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      controls,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ── Header: back, title + page, text-panel toggle ────────────────────────────

class _ReaderHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showText;
  final VoidCallback onToggleText;

  const _ReaderHeader({
    required this.title,
    required this.subtitle,
    required this.showText,
    required this.onToggleText,
  });

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _ink,
            height: 1.3,
          ),
        ),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: _inkSoft,
            height: 1.3,
          ),
        ),
      ],
    );

    return Row(
      children: [
        _CircleButton(
          icon: Icons.arrow_back_ios_new_rounded,
          semanticLabel: 'Kembali',
          onTap: () => Navigator.maybePop(context),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: showText
              ? titleBlock
              // Over the picture the title needs its own backing to stay
              // readable.
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: titleBlock,
                  ),
                ),
        ),
        const SizedBox(width: 10),
        _CircleButton(
          icon: showText ? Icons.fullscreen_rounded : Icons.notes_rounded,
          semanticLabel: showText ? 'Sembunyikan teks' : 'Tampilkan teks',
          onTap: onToggleText,
        ),
      ],
    );
  }
}

// ── Story text card ──────────────────────────────────────────────────────────

class _TextCard extends StatelessWidget {
  final DongengPage page;
  const _TextCard({required this.page});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [...previous, if (current != null) current],
          ),
          child: Text(
            page.text,
            key: ValueKey(page.id),
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: _ink,
              height: 1.75,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Segmented page progress ─────────────────────────────────────────────────

class _PageProgress extends StatelessWidget {
  final int current;
  final int total;

  const _PageProgress({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  color: i <= current ? AppColors.ctaRust : _trackIdle,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Prev / audio / next ─────────────────────────────────────────────────────

class _ReaderControls extends StatelessWidget {
  final Widget prevButton;
  final Widget nextButton;
  final bool hasAudio;
  final bool isPlaying;
  final VoidCallback onAudio;

  const _ReaderControls({
    required this.prevButton,
    required this.nextButton,
    required this.hasAudio,
    required this.isPlaying,
    required this.onAudio,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        prevButton,
        const SizedBox(width: 10),
        Expanded(
          child: hasAudio
              ? _AudioButton(isPlaying: isPlaying, onTap: onAudio)
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 10),
        nextButton,
      ],
    );
  }
}

class _SpeedButton extends StatelessWidget {
  final NarrationSpeed speed;
  final VoidCallback onTap;

  const _SpeedButton({required this.speed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kecepatan suara: ${speed.label}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: _audioPill,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.speed_rounded, size: 18, color: _audioInk),
                  const SizedBox(width: 6),
                  Text(
                    speed.label,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _audioInk,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AudioButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTap;

  const _AudioButton({required this.isPlaying, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _audioPill,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 20,
                color: _audioInk,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  isPlaying ? 'Jeda suara' : 'Putar suara',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _audioInk,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final bool enabled;
  final bool filled;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.semanticLabel,
    required this.enabled,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (filled) {
      bg = enabled
          ? AppColors.ctaRust
          : AppColors.ctaRust.withValues(alpha: 0.35);
      fg = Colors.white;
    } else {
      bg = AppColors.white;
      fg = enabled ? _ink : _disabledIcon;
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon, size: 30, color: fg),
          ),
        ),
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
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: _ink),
          ),
        ),
      ),
    );
  }
}

// ── One page's picture ────────────────────────────────────────────────────────

class _PageImage extends StatelessWidget {
  final DongengPage page;

  const _PageImage({required this.page});

  @override
  Widget build(BuildContext context) {
    return Image(
      image: MediaCache.image(page.imageUrl),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const ColoredBox(
              color: AppColors.creamCard,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.ctaRust),
              ),
            ),
      errorBuilder: (_, __, ___) => Container(
        color: const Color(0xFFFFE0B2),
        child: const Icon(
          Icons.image_not_supported,
          size: 64,
          color: Colors.orange,
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Audio-only player — COMMENTED OUT (_PageReaderView handles all dongeng types)
// ══════════════════════════════════════════════════════════════════════════════

// class _AudioPlayerView extends StatefulWidget {
//   final DongengResponse dongeng;
//   const _AudioPlayerView({required this.dongeng});
//   @override
//   State<_AudioPlayerView> createState() => _AudioPlayerViewState();
// }
//
// class _AudioPlayerViewState extends State<_AudioPlayerView> {
//   late final AudioPlayer _player;
//   bool _hasError = false;
//   @override
//   void initState() { super.initState(); _player = AudioPlayer(); _initAudio(); }
//   Future<void> _initAudio() async {
//     try { await _player.setUrl(widget.dongeng.audioUrl); }
//     catch (_) { if (mounted) setState(() => _hasError = true); }
//   }
//   @override
//   void dispose() { _player.dispose(); super.dispose(); }
//   @override
//   Widget build(BuildContext context) { ... }
// }

// ══════════════════════════════════════════════════════════════════════════════
// No content fallback
// ══════════════════════════════════════════════════════════════════════════════

class _NoContentView extends StatelessWidget {
  final DongengResponse dongeng;

  const _NoContentView({required this.dongeng});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Positioned(
            left: 14,
            top: 14,
            child: _CircleButton(
              icon: Icons.arrow_back_ios_new_rounded,
              semanticLabel: 'Kembali',
              onTap: () => Navigator.maybePop(context),
            ),
          ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image(
                  image: MediaCache.image(dongeng.imageUrl),
                  height: 140,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.book,
                    size: 64,
                    color: AppColors.ctaRust,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  dongeng.title,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Konten dongeng belum tersedia.',
                  style: GoogleFonts.poppins(fontSize: 14, color: _inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
