import 'dart:async';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:arunika_app/data/models/response/dongeng_page.dart';
import 'package:arunika_app/data/models/response/dongeng_response.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_bloc.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_event.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/dongeng_detail_state.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/full_screen_controls.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/narration_player.dart';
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
const _trackIdle = Color(0xFFEDE3D8);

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
  // Text hidden means full screen: the picture, with controls that a tap on it
  // hides and shows.
  bool _showText = true;
  bool _showControls = true;
  bool _speedMenuOpen = false;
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
  // For the seek bar only, so the page isn't rebuilt on every tick.
  final _position = ValueNotifier(Duration.zero);
  final _duration = ValueNotifier(Duration.zero);
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  // Null until read from the device; the speed choices wait for it, so a
  // stored level can't overwrite a tap.
  NarrationSpeed? _speed;
  late final Future<void> _speedLoaded = _loadSpeed();

  @override
  void initState() {
    super.initState();
    _speedLoaded; // start reading now, not at the first play
    _positionSub = _audioPlayer.positionStream.listen(
      (at) => _position.value = at,
    );
    _durationSub = _audioPlayer.durationStream.listen(
      (length) => _duration.value = length ?? Duration.zero,
    );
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
      _speedMenuOpen = false;
      final stopped = _audioPlayer.stop();
      _loadedAudioUrl = null;
      _position.value = Duration.zero;
      _duration.value = Duration.zero;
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
    _positionSub?.cancel();
    _durationSub?.cancel();
    _position.dispose();
    _duration.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadSpeed() async {
    var speed = NarrationSpeed.biasa;
    try {
      speed = await NarrationSpeedStore.load();
    } catch (e) {
      AppLogger.warning('Narration speed not read', name: 'Dongeng', error: e);
    }
    if (mounted) setState(() => _speed = speed);
  }

  Future<void> _setSpeed(NarrationSpeed speed) async {
    setState(() {
      _speed = speed;
      _speedMenuOpen = false;
    });
    await _audioPlayer.setSpeed(speed.rate);
    await NarrationSpeedStore.save(speed);
  }

  Future<void> _seek(Duration to) async {
    _autoTurn?.cancel();
    // A finished player is still "playing" and would start again by itself.
    if (_audioPlayer.processingState == ProcessingState.completed) {
      await _audioPlayer.pause();
    }
    _position.value = to;
    await _audioPlayer.seek(to);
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

  void _toggleText() {
    setState(() {
      _showText = !_showText;
      _showControls = true;
      _speedMenuOpen = false;
    });
    SystemChrome.setEnabledSystemUIMode(
      _showText ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
    );
  }

  void _toggleSpeedMenu() => setState(() => _speedMenuOpen = !_speedMenuOpen);

  // A tap on the full-screen picture puts away the speed menu first.
  void _tapPicture() => setState(() {
    if (_speedMenuOpen) {
      _speedMenuOpen = false;
    } else {
      _showControls = !_showControls;
    }
  });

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
    final onPrevious = state.isFirstPage
        ? null
        : () => _turn(TurnDirection.backward);
    final onNext = state.isLastPage ? null : () => _turn(TurnDirection.forward);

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
      // Picture fills the whole screen, edge to edge; the header floats at
      // the top and the controls at the bottom.
      return Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: _showControls
                  ? 'Sembunyikan kontrol'
                  : 'Tampilkan kontrol',
              onTap: _tapPicture,
              child: GestureDetector(
                excludeFromSemantics: true,
                onTap: _tapPicture,
                child: curl,
              ),
            ),
          ),
          if (_showControls) ...[
            const _Scrim(top: true),
            const _Scrim(top: false),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
                child: Stack(
                  children: [
                    Positioned(left: 0, top: 0, right: 0, child: header),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: FullScreenControls(
                        hasAudio: hasAudio,
                        isPlaying: _isPlaying,
                        onPlayPause: () => _toggleAudio(page.audioUrl),
                        speed: _speed,
                        onSpeed: _setSpeed,
                        speedMenuOpen: _speedMenuOpen,
                        onToggleSpeedMenu: _toggleSpeedMenu,
                        position: _position,
                        duration: _duration,
                        onSeek: _seek,
                        onPrevious: onPrevious,
                        onNext: onNext,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (hasAudio)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: NarrationProgressLine(
                key: const ValueKey('narration-progress-line'),
                position: _position,
                duration: _duration,
              ),
            ),
        ],
      );
    }

    final player = NarrationPlayer(
      hasAudio: hasAudio,
      isPlaying: _isPlaying,
      onPlayPause: () => _toggleAudio(page.audioUrl),
      speed: _speed,
      onSpeed: _setSpeed,
      position: _position,
      duration: _duration,
      onSeek: _seek,
      onPrevious: onPrevious,
      onNext: onNext,
    );

    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: curl,
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final panelWidth = (constraints.maxWidth * 0.47)
                .clamp(260.0, 400.0)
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
                      const SizedBox(height: 10),
                      _PageProgress(
                        current: state.currentPageIndex,
                        total: totalPages,
                      ),
                      const SizedBox(height: 10),
                      player,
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
    final onPicture = !showText;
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
            color: onPicture ? AppColors.white : _ink,
            height: 1.3,
          ),
        ),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: onPicture
                ? AppColors.white.withValues(alpha: 0.85)
                : _inkSoft,
            height: 1.3,
          ),
        ),
      ],
    );

    return Row(
      children: [
        ReaderRoundButton(
          icon: Icons.arrow_back_ios_new_rounded,
          semanticLabel: 'Kembali',
          onTap: () => Navigator.maybePop(context),
          onPicture: onPicture,
          size: 44,
          iconSize: 20,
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
                      horizontal: 16,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: readerGlass,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: titleBlock,
                  ),
                ),
        ),
        const SizedBox(width: 10),
        ReaderRoundButton(
          icon: showText ? Icons.fullscreen_rounded : Icons.notes_rounded,
          semanticLabel: showText ? 'Sembunyikan teks' : 'Tampilkan teks',
          onTap: onToggleText,
          onPicture: onPicture,
          size: 44,
          iconSize: 20,
        ),
      ],
    );
  }
}

/// Darkens the top or bottom of the picture so the controls read on it.
class _Scrim extends StatelessWidget {
  final bool top;

  const _Scrim({required this.top});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      height: top ? 100 : 130,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: const [Color(0x99000000), Color(0x00000000)],
            ),
          ),
        ),
      ),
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
            child: ReaderRoundButton(
              icon: Icons.arrow_back_ios_new_rounded,
              semanticLabel: 'Kembali',
              onTap: () => Navigator.maybePop(context),
              size: 44,
              iconSize: 20,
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
