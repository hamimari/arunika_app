import 'dart:async';

import 'package:arunika_app/core/media/media_cache.dart';
import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:arunika_app/presentation/screens/arscanner/ar_core_screen.dart';
import 'package:arunika_app/presentation/screens/vocab/ar_card_detail_widgets.dart';
import 'package:arunika_app/presentation/widgets/app_toast.dart';
import 'package:arunika_app/services/favorite_cards.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

// The sheet never takes more of the screen than this, so the picture stays.
const _sheetMaxShare = 0.72;

/// An AR card ("Kartu Detail v4A"): its picture, its name and category, one
/// fun fact that opens up and can be read aloud, and the AR button.
class ArCardDetailScreen extends StatefulWidget {
  final ArCardResponse card;

  /// Replaced in tests; the screen otherwise makes and loads its own player.
  final AudioPlayer? audioPlayer;
  final LoadAudio? loadAudio;

  const ArCardDetailScreen({
    super.key,
    required this.card,
    this.audioPlayer,
    this.loadAudio,
  });

  @override
  State<ArCardDetailScreen> createState() => _ArCardDetailScreenState();
}

class _ArCardDetailScreenState extends State<ArCardDetailScreen> {
  late final AudioPlayer _player = widget.audioPlayer ?? AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;
  bool _reading = false;
  // Recordings still to play after the current one.
  List<String> _queue = [];
  // Grows on every tap, so a slow load that was overtaken does not play.
  int _request = 0;
  bool _favorite = false;

  ArCardResponse get card => widget.card;

  // Without facts of its own, the card's description is the one fact.
  List<ArCardFact> get _facts => card.facts.isNotEmpty
      ? card.facts
      : [
          if (card.description.trim().isNotEmpty)
            ArCardFact(text: card.description.trim()),
        ];

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen((state) {
      if (state.processingState != ProcessingState.completed || !_reading) {
        return;
      }
      if (_queue.isEmpty) {
        _stopReading();
      } else {
        _playNext(_request);
      }
    });
    final id = card.id;
    if (id != null) {
      FavoriteCards.contains(id).then((saved) {
        if (mounted) setState(() => _favorite = saved);
      });
    }
  }

  @override
  void dispose() {
    _playerSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _stopReading() async {
    _request++;
    _queue = [];
    if (mounted) setState(() => _reading = false);
    await _player.stop();
  }

  /// Reads the facts aloud, one recording after the other; again stops it.
  Future<void> _toggleReading(List<String> urls) async {
    if (urls.isEmpty) return;
    if (_reading) return _stopReading();
    final request = ++_request;
    _queue = [...urls];
    setState(() => _reading = true);
    await _playNext(request);
  }

  Future<void> _playNext(int request) async {
    if (_queue.isEmpty) return;
    final url = _queue.removeAt(0);
    bool overtaken() => !mounted || request != _request;
    try {
      await _player.stop();
      if (overtaken()) return;
      await (widget.loadAudio ?? MediaCache.setAudioUrl)(_player, url);
      if (overtaken()) return;
      await _player.play();
    } catch (_) {
      if (!mounted || request != _request) return;
      _queue = [];
      setState(() => _reading = false);
      showAppToast(context, 'Suara belum bisa diputar.', kind: ToastKind.error);
    }
  }

  Future<void> _toggleFavorite() async {
    final id = card.id;
    if (id == null) return;
    setState(() => _favorite = !_favorite);
    await FavoriteCards.set(id, favorite: _favorite);
  }

  void _openAr() {
    _stopReading();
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
    final topInset = MediaQuery.paddingOf(context).top;
    final fact = FactText.of(_facts);
    final urls = [
      for (final f in _facts)
        if (f.audioUrl.isNotEmpty) f.audioUrl,
    ];

    return Scaffold(
      backgroundColor: parseCardColor(card.bgColor),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: CardStage(card: card)),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: topInset + 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StageButton(
                          label: 'Kembali',
                          asset: '$cardIconDir/ic_back.svg',
                          onTap: () => Navigator.maybePop(context),
                        ),
                        StageButton(
                          key: const ValueKey('favorite'),
                          label: _favorite
                              ? 'Hapus dari favorit'
                              : 'Simpan ke favorit',
                          asset: _favorite
                              ? '$cardIconDir/ic_heart_filled.svg'
                              : '$cardIconDir/ic_heart.svg',
                          color: cardAccent,
                          onTap: _toggleFavorite,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * _sheetMaxShare,
              ),
              child: SheetSurface(
                key: const ValueKey('fact-sheet'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CardHeading(
                      title: card.title ?? 'Kartu AR',
                      category: card.resolvedCategoryName,
                    ),
                    if (fact != null)
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          child: FactPanel(
                            fact: fact,
                            canSpeak: urls.isNotEmpty,
                            playing: _reading,
                            onSpeak: () => _toggleReading(urls),
                          ),
                        ),
                      ),
                    ArButtonBar(onTap: _openAr),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
