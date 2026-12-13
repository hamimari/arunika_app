import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/angka/question_generator.dart';
import 'package:arunika_app/core/media/media_cache.dart';
import 'package:arunika_app/presentation/screens/angka/angka_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Belajar Angka palette (design: blue accents on a warm page).
class AngkaColors {
  static const blue = Color(0xFF255C9E);
  static const blueText = Color(0xFF2F5FA8);
  static const sky = Color(0xFFE3EDFB);
  static const peach = Color(0xFFFDEEDD);
  static const track = Color(0xFFE6DED5);
  static const gold = Color(0xFFE3A21A);

  /// Numeral colours cycle every five numbers, as in the design.
  static const numerals = <(Color fg, Color edge)>[
    (Color(0xFFC85A1A), Color(0xFFF6C9A6)),
    (Color(0xFF2F5FA8), Color(0xFFB9CDEE)),
    (Color(0xFF1F7A6A), Color(0xFFAEDDD3)),
    (Color(0xFF6A4FB3), Color(0xFFD3C8F0)),
    (Color(0xFF9A6A0C), Color(0xFFF1DDA6)),
  ];

  static (Color, Color) numeral(int value) =>
      numerals[(value + numerals.length - 1) % numerals.length];

  /// The picture panel's tint per layout, as in the design.
  static Color area(String layout) => switch (layout) {
    'two_rows' => const Color(0xFFEAF2FB),
    'circle' => const Color(0xFFE6F4F1),
    'ten_frame' => const Color(0xFFF6EEE3),
    'mixed' => const Color(0xFFFFF6DA),
    _ => peach,
  };
}

/// Opens the Akses Premium paywall (behind the parental gate) and refreshes
/// Belajar Angka when the parent comes back, so a new subscription unlocks
/// numbers and levels in place.
Future<void> openAngkaPaywall(BuildContext context) async {
  final cubit = context.read<AngkaCubit>();
  await GoRouter.of(context).push('/premium');
  await cubit.load(force: true);
}

/// Rounded white square icon button used in the Angka headers.
class AngkaSquareButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const AngkaSquareButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: SizedBox(width: 48, height: 48, child: Icon(icon, size: 26)),
        ),
      ),
    );
  }
}

/// The round blue speaker button.
class AngkaSpeakerButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  final bool filled;

  const AngkaSpeakerButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: filled ? AngkaColors.blue : AppColors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              Icons.volume_up_rounded,
              color: filled ? AppColors.white : AngkaColors.blue,
            ),
          ),
        ),
      ),
    );
  }
}

/// Three stars, [earned] of them filled.
class AngkaStars extends StatelessWidget {
  final int earned;
  final double size;

  const AngkaStars({super.key, required this.earned, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppStrings.angkaStarsLabel(earned),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < earned ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < earned ? AngkaColors.gold : AngkaColors.track,
            ),
        ],
      ),
    );
  }
}

/// A library picture: the object's image, or a soft dot while it loads or
/// when there's none.
class AngkaPicture extends StatelessWidget {
  final String url;
  final double size;

  const AngkaPicture({super.key, required this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFF2B8A0),
      ),
    );
    if (url.isEmpty) return placeholder;
    return Image(
      image: MediaCache.image(url),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// The question's pictures at their generated positions, scaled from the
/// 320 × 240 box: empty ten-frame cells under them, distractor pictures
/// beside them (never numbered). Marked pictures carry their count number;
/// [revealed] numbers the first n targets in order instead (counting
/// together after the last wrong try), and dims the distractors.
class AngkaPictureArea extends StatelessWidget {
  final AngkaQuestion question;
  final String imageUrl;
  final String distractorUrl;
  final List<int> marks;
  final int? revealed;
  final ValueChanged<int>? onTapPicture;

  const AngkaPictureArea({
    super.key,
    required this.question,
    required this.imageUrl,
    this.distractorUrl = '',
    this.marks = const [],
    this.revealed,
    this.onTapPicture,
  });

  @override
  Widget build(BuildContext context) {
    final reveal = revealed;
    return Container(
      decoration: BoxDecoration(
        color: AngkaColors.area(question.layout),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(10),
      child: AspectRatio(
        aspectRatio: AngkaGenerator.areaWidth / AngkaGenerator.areaHeight,
        child: LayoutBuilder(
          builder: (context, c) {
            final scale = c.maxWidth / AngkaGenerator.areaWidth;
            final side = question.size * scale;
            final cell = AngkaGenerator.tenFrameCell * scale;
            return Stack(
              children: [
                for (final p in question.cells)
                  Positioned(
                    left: p.x * scale - cell / 2,
                    top: p.y * scale - cell / 2,
                    width: cell,
                    height: cell,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFD9CDBF)),
                      ),
                    ),
                  ),
                for (var i = 0; i < question.distractorPoints.length; i++)
                  Positioned(
                    left: question.distractorPoints[i].x * scale - side / 2,
                    top: question.distractorPoints[i].y * scale - side / 2,
                    width: side,
                    height: side,
                    child: ExcludeSemantics(
                      child: AnimatedOpacity(
                        key: ValueKey('angka-distractor-$i'),
                        opacity: reveal == null ? 1 : 0.35,
                        duration: const Duration(milliseconds: 200),
                        child: AngkaPicture(url: distractorUrl, size: side),
                      ),
                    ),
                  ),
                for (var i = 0; i < question.points.length; i++)
                  Positioned(
                    left: question.points[i].x * scale - side / 2,
                    top: question.points[i].y * scale - side / 2,
                    width: side,
                    height: side,
                    child: _Picture(
                      key: ValueKey('angka-picture-$i'),
                      url: imageUrl,
                      size: side,
                      number: reveal != null
                          ? (i < reveal ? i + 1 : null)
                          : _numberOf(i),
                      onTap: onTapPicture == null || reveal != null
                          ? null
                          : () => onTapPicture!(i),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  int? _numberOf(int i) {
    final m = marks.indexOf(i);
    return m < 0 ? null : m + 1;
  }
}

class _Picture extends StatelessWidget {
  final String url;
  final double size;
  final int? number;
  final VoidCallback? onTap;

  const _Picture({
    super.key,
    required this.url,
    required this.size,
    this.number,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final n = number;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedScale(
            scale: n == null ? 1 : 1.08,
            duration: const Duration(milliseconds: 180),
            child: AngkaPicture(url: url, size: size),
          ),
          if (n != null)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AngkaColors.blue,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.white, width: 2),
                ),
                child: Text(
                  '$n',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The answer pad: 1–9, delete, 0 and "Periksa". Keys are at least 56 px
/// tall and Periksa is disabled while the box is empty.
class AngkaNumberPad extends StatelessWidget {
  final ValueChanged<int> onDigit;
  final VoidCallback onDelete;
  final VoidCallback? onCheck;

  const AngkaNumberPad({
    super.key,
    required this.onDigit,
    required this.onDelete,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> keys) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: keys[i]),
          ],
        ],
      ),
    );
    Widget digit(int d) => _PadKey(
      key: ValueKey('angka-key-$d'),
      label: '$d',
      onTap: () => onDigit(d),
    );
    return Column(
      children: [
        row([digit(1), digit(2), digit(3)]),
        row([digit(4), digit(5), digit(6)]),
        row([digit(7), digit(8), digit(9)]),
        row([
          _PadKey(
            key: const ValueKey('angka-key-delete'),
            label: AppStrings.angkaDelete,
            icon: Icons.backspace_outlined,
            background: const Color(0xFFF1EBE4),
            onTap: onDelete,
          ),
          digit(0),
          _PadKey(
            key: const ValueKey('angka-key-check'),
            label: AppStrings.angkaCheck,
            background: AppColors.ctaRust,
            foreground: AppColors.white,
            onTap: onCheck,
          ),
        ]),
      ],
    );
  }
}

class _PadKey extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  const _PadKey({
    super.key,
    required this.label,
    this.icon,
    this.background = AppColors.white,
    this.foreground = AppColors.textDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Semantics(
      button: true,
      enabled: !disabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: disabled ? background.withValues(alpha: 0.4) : background,
        borderRadius: BorderRadius.circular(16),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: const Border(
                bottom: BorderSide(color: Color(0x14000000), width: 3),
              ),
            ),
            child: icon != null
                ? Icon(icon, color: foreground)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: AppTextStyles.heading.copyWith(
                        fontSize: label.length > 1 ? 18 : 26,
                        color: foreground,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The "1–10" badge of a level card.
class AngkaRangeBadge extends StatelessWidget {
  final String label;
  final bool strong;
  final bool muted;

  const AngkaRangeBadge({
    super.key,
    required this.label,
    this.strong = false,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = strong
        ? AngkaColors.blue
        : muted
        ? AppColors.white
        : AngkaColors.sky;
    final fg = strong
        ? AppColors.white
        : muted
        ? AppColors.textMedium
        : AngkaColors.blue;
    return Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            label,
            style: AppTextStyles.heading.copyWith(fontSize: 20, color: fg),
          ),
        ),
      ),
    );
  }
}

/// Pilih dari 3: three big number buttons. A tried number turns grey and
/// stays disabled ("Angka 5, sudah dicoba").
class AngkaPickButtons extends StatelessWidget {
  final List<int> options;
  final List<int> tried;
  final ValueChanged<int>? onPick;

  const AngkaPickButtons({
    super.key,
    required this.options,
    required this.tried,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _option(options[i])),
        ],
      ],
    );
  }

  Widget _option(int v) {
    final used = tried.contains(v);
    final enabled = !used && onPick != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: used ? 'Angka $v, sudah dicoba' : 'Angka $v',
      excludeSemantics: true,
      child: Material(
        color: used ? const Color(0xFFEFE9E2) : AppColors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          key: ValueKey('angka-pick-$v'),
          borderRadius: BorderRadius.circular(22),
          onTap: enabled ? () => onPick!(v) : null,
          child: Container(
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: used
                  ? Border.all(color: const Color(0xFFD3C8BC), width: 2)
                  : const Border(
                      bottom: BorderSide(color: Color(0xFFB9D0EA), width: 5),
                    ),
            ),
            child: Text(
              '$v',
              style: AppTextStyles.displayLarge.copyWith(
                fontSize: 44,
                color: used ? const Color(0xFFB3A79B) : AngkaColors.blue,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Ada 4 apel!" — shown after the last wrong try, once the pictures have
/// been counted together.
class AngkaRevealCard extends StatelessWidget {
  final int count;
  final String benda;

  const AngkaRevealCard({super.key, required this.count, required this.benda});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('angka-reveal'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4EC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.displayLarge.copyWith(
                fontSize: 30,
                color: const Color(0xFF1C6E45),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.angkaRevealTitle(count, benda),
                  style: AppTextStyles.heading.copyWith(fontSize: 18),
                ),
                Text(
                  AppStrings.angkaRevealBody(count),
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A level's picture-layout glyph (dots in a row, a dice face, a circle…),
/// in place of the range badge inside a stage where every level shares the
/// range.
class AngkaLayoutBadge extends StatelessWidget {
  final String layout;
  final bool muted;

  const AngkaLayoutBadge({super.key, required this.layout, this.muted = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: muted ? AppColors.white : AngkaColors.sky,
        borderRadius: BorderRadius.circular(14),
      ),
      child: CustomPaint(
        painter: _LayoutGlyph(
          layout,
          muted ? const Color(0xFFB8ADA2) : AngkaColors.blue,
        ),
      ),
    );
  }
}

class _LayoutGlyph extends CustomPainter {
  final String layout;
  final Color color;

  _LayoutGlyph(this.layout, this.color);

  static const _dots = <String, List<(double, double)>>{
    'row': [(6, 18), (14, 18), (22, 18), (30, 18)],
    'dice': [(8, 8), (28, 8), (18, 18), (8, 28), (28, 28)],
    'two_rows': [
      (6, 12),
      (13, 12),
      (20, 12),
      (27, 12),
      (34, 12),
      (6, 24),
      (13, 24),
    ],
    'scatter': [(7, 9), (20, 6), (30, 14), (12, 21), (24, 26), (8, 31)],
    'circle': [(18, 5), (29, 11), (29, 23), (18, 29), (7, 23), (7, 11)],
    'mixed': [(8, 9), (26, 8), (16, 19), (29, 25), (9, 29)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final s = size.width / 36;
    canvas.translate(0, (size.height - 36 * s) / 2);
    if (layout == 'ten_frame') {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (var r = 0; r < 2; r++) {
        for (var c = 0; c < 5; c++) {
          final rect = Rect.fromLTWH(
            (4 + c * 6) * s,
            (11 + r * 7) * s,
            5 * s,
            5 * s,
          );
          canvas.drawRect(rect, stroke);
          if (r == 0 || c < 2) canvas.drawCircle(rect.center, 1.6 * s, paint);
        }
      }
      return;
    }
    for (final (x, y) in _dots[layout] ?? _dots['scatter']!) {
      canvas.drawCircle(Offset(x * s, y * s), 3 * s, paint);
    }
  }

  @override
  bool shouldRepaint(_LayoutGlyph old) =>
      old.layout != layout || old.color != color;
}

/// Numbers as chips: traced ones in blue ("sudah rapi"), [current] outlined.
/// Tracing is never scored, so there's no "wrong" state.
class AngkaDigitChips extends StatelessWidget {
  final List<int> numbers;
  final List<int> done;
  final int? current;

  const AngkaDigitChips({
    super.key,
    required this.numbers,
    required this.done,
    this.current,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final d in numbers)
          Semantics(
            label:
                'Angka $d${d == current
                    ? ', sedang dikerjakan'
                    : done.contains(d)
                    ? ', sudah rapi'
                    : ', belum dicoba'}',
            excludeSemantics: true,
            child: Container(
              key: ValueKey('angka-rapi-$d'),
              width: 30,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: d == current
                    ? const Color(0xFFFFF4EC)
                    : done.contains(d)
                    ? AngkaColors.sky
                    : AppColors.warmPage,
                borderRadius: BorderRadius.circular(10),
                border: d == current
                    ? Border.all(color: AppColors.ctaRust, width: 1.5)
                    : done.contains(d)
                    ? null
                    : Border.all(color: const Color(0xFFEFE8E0)),
              ),
              // Two digits at large text shrink to stay inside the chip.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$d',
                  style: AppTextStyles.subheading.copyWith(
                    color: d == current
                        ? AppColors.ctaRust
                        : done.contains(d)
                        ? AngkaColors.blue
                        : const Color(0xFFB5ADA5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
