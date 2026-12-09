// The parts of the AR card detail page; colours and sizes follow the
// "Kartu Detail v4A" design.
import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/media/media_cache.dart';
import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

const cardAccent = Color(0xFFC8581A);
const cardInk = _ink;
const _ink = Color(0xFF231F1C);
const _inkSoft = Color(0xFF4A423B);
const _cream = Color(0xFFFBF6F0);
const _factTitle = Color(0xFF7A2E0A);
const _readMore = Color(0xFF8A3A0E);
const _pillBg = Color(0xFFE6F2D8);
const _pillInk = Color(0xFF2F5E14);
const _buttonShadow = [
  BoxShadow(color: Color(0x330A3264), blurRadius: 12, offset: Offset(0, 4)),
];

const cardIconDir = 'assets/icons/card_detail';

Color parseCardColor(String hex) {
  final h = hex.replaceAll('#', '');
  final value = h.length == 6 ? int.tryParse('FF$h', radix: 16) : null;
  return value == null ? const Color(0xFFFFF3E0) : Color(value);
}

TextStyle _text(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = _ink,
  double height = 1.3,
}) => GoogleFonts.poppins(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// One of the icons of the design; [color] tints it, and a null colour keeps
/// the drawing's own (the sticker).
class CardIcon extends StatelessWidget {
  final String asset;
  final double size;
  final Color? color;

  const CardIcon(this.asset, {super.key, this.size = 24, this.color});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
  );
}

/// The card picture, filling the stage.
class CardStage extends StatelessWidget {
  final ArCardResponse card;

  const CardStage({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    Widget emoji() => Center(
      child: Text(card.resolvedEmoji, style: const TextStyle(fontSize: 120)),
    );
    if (card.imageUrl.isEmpty) return emoji();
    return Image(
      image: MediaCache.image(card.imageUrl),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      semanticLabel: card.title,
      errorBuilder: (_, __, ___) => emoji(),
    );
  }
}

/// A round button floating over the picture.
class StageButton extends StatelessWidget {
  final String label;
  final String asset;
  final Color color;
  final VoidCallback onTap;

  const StageButton({
    super.key,
    required this.label,
    required this.asset,
    required this.onTap,
    this.color = _ink,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: _buttonShadow,
        ),
        child: Material(
          color: AppColors.white.withValues(alpha: 0.92),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(child: CardIcon(asset, color: color)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The cream sheet under the picture.
class SheetSurface extends StatelessWidget {
  final Widget child;
  const SheetSurface({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Color(0x400A3264),
            blurRadius: 30,
            offset: Offset(0, -10),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// The name, and a pill with the category.
class CardHeading extends StatelessWidget {
  final String title;
  final String category;

  const CardHeading({super.key, required this.title, required this.category});

  @override
  Widget build(BuildContext context) {
    final animal = category.toLowerCase().contains('hewan');
    // The heading does not scroll, so very large text is capped to keep room
    // for the fact below it.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Row(
          children: [
            Expanded(
              // A long name shrinks to stay on one line.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  maxLines: 1,
                  style: _text(34, weight: FontWeight.w700, height: 1.1),
                ),
              ),
            ),
            if (category.isNotEmpty) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: DecoratedBox(
                  key: const ValueKey('category-pill'),
                  decoration: BoxDecoration(
                    color: _pillBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CardIcon(
                          animal
                              ? 'assets/icons/more/ic_paw.svg'
                              : 'assets/icons/more/ic_cards.svg',
                          size: 18,
                          color: _pillInk,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              14,
                              weight: FontWeight.w600,
                              color: _pillInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A fun fact told as one lead sentence and the rest.
class FactText {
  final String lead;

  /// What follows the lead, one paragraph per fact.
  final List<String> detail;

  const FactText(this.lead, this.detail);

  /// The first sentence of the first fact is the lead; the rest of it and
  /// the other facts follow as detail. Null when there is nothing to tell.
  static FactText? of(List<ArCardFact> facts) {
    final texts = [
      for (final f in facts)
        if (f.text.trim().isNotEmpty) f.text.trim(),
    ];
    if (texts.isEmpty) return null;
    final first = texts.first;
    final end = RegExp(r'[.!?…]+(\s+|$)').firstMatch(first);
    final lead = end == null ? first : first.substring(0, end.end).trim();
    final rest = first.substring(lead.length).trim();
    return FactText(lead, [if (rest.isNotEmpty) rest, ...texts.skip(1)]);
  }
}

/// "Fakta seru": the lead sentence, a few lines of detail that open up, and
/// a button that reads it aloud.
class FactPanel extends StatefulWidget {
  final FactText fact;
  final bool canSpeak;
  final bool playing;
  final VoidCallback onSpeak;

  const FactPanel({
    super.key,
    required this.fact,
    required this.canSpeak,
    required this.playing,
    required this.onSpeak,
  });

  @override
  State<FactPanel> createState() => _FactPanelState();
}

class _FactPanelState extends State<FactPanel> {
  static const _previewLines = 2;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final fact = widget.fact;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final detailStyle = _text(15.5, color: _inkSoft, height: 1.5);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A5A3A1E),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CardIcon('$cardIconDir/sticker_heart_face.svg', size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Fakta seru',
                    style: _text(
                      15,
                      weight: FontWeight.w600,
                      color: _factTitle,
                    ),
                  ),
                ),
                if (widget.canSpeak)
                  _SpeakButton(playing: widget.playing, onTap: widget.onSpeak),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              fact.lead,
              key: const ValueKey('fact-lead'),
              style: _text(20, weight: FontWeight.w700, height: 1.35),
            ),
            if (fact.detail.isNotEmpty) ...[
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final painter = TextPainter(
                    text: TextSpan(text: fact.detail.first, style: detailStyle),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: _previewLines,
                  )..layout(maxWidth: constraints.maxWidth);
                  final more =
                      painter.didExceedMaxLines || fact.detail.length > 1;
                  painter.dispose();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSize(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, text) in fact.detail.indexed)
                              if (_expanded || i == 0)
                                Padding(
                                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                                  child: Text(
                                    text,
                                    key: ValueKey('fact-detail-$i'),
                                    maxLines: _expanded ? null : _previewLines,
                                    overflow: _expanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                    style: detailStyle,
                                  ),
                                ),
                          ],
                        ),
                      ),
                      if (more)
                        _ReadMore(
                          expanded: _expanded,
                          onTap: () => setState(() => _expanded = !_expanded),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SpeakButton extends StatelessWidget {
  final bool playing;
  final VoidCallback onTap;
  const _SpeakButton({required this.playing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: playing ? 'Hentikan suara' : 'Dengarkan fakta seru',
      child: Material(
        key: const ValueKey('speak-facts'),
        color: cardAccent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: playing
                  ? const Icon(
                      Icons.stop_rounded,
                      size: 22,
                      color: AppColors.white,
                    )
                  : const CardIcon(
                      '$cardIconDir/ic_speaker_filled.svg',
                      size: 22,
                      color: AppColors.white,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadMore extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;
  const _ReadMore({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        key: const ValueKey('read-more'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  expanded ? 'Tutup' : 'Baca selengkapnya',
                  style: _text(14, weight: FontWeight.w600, color: _readMore),
                ),
              ),
              const SizedBox(width: 4),
              Transform.rotate(
                angle: expanded ? -1.5708 : 1.5708,
                child: const CardIcon(
                  '$cardIconDir/ic_chevron_right.svg',
                  size: 18,
                  color: _readMore,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The orange "Hidupkan dengan AR" button at the foot of the page.
class ArButtonBar extends StatelessWidget {
  final VoidCallback onTap;
  const ArButtonBar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 60,
            minWidth: double.infinity,
          ),
          child: ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: cardAccent,
              foregroundColor: AppColors.white,
              elevation: 6,
              shadowColor: cardAccent.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CardIcon(
                    '$cardIconDir/ic_ar_cube.svg',
                    size: 26,
                    color: AppColors.white,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'Hidupkan dengan AR',
                      style: _text(
                        17,
                        weight: FontWeight.w700,
                        color: AppColors.white,
                      ),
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
