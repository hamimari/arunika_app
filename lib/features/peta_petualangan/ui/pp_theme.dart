import 'package:arunika_app/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours and type of Peta Petualangan. Poppins, never above weight 700.
class PpColors {
  static const tint = Color(0xFFFFF3D1);
  static const ink = Color(0xFF8A6400);
  static const page = AppColors.warmPage;
  static const primary = Color(0xFFC8581A);
  static const child = Color(0xFFC8581A);
  static const parent = Color(0xFF245C9A);
  static const unsafe = Color(0xFFC0361F);
  static const found = Color(0xFF1F7A4D);
  static const grass = Color(0xFFDCEFC8);
  static const floor = Color(0xFFF6E7D0);
  static const skyTop = Color(0xFFBFE3F7);
  static const skyBottom = Color(0xFFEAF6FD);

  /// The 12 colouring colours (stroke `color` is an index).
  static const palette = [
    Color(0xFFD64545),
    Color(0xFFE8833A),
    Color(0xFFF2C14E),
    Color(0xFF6BCB77),
    Color(0xFF2E7D4F),
    Color(0xFF4FB3C8),
    Color(0xFF3D6FD1),
    Color(0xFF7B5BC4),
    Color(0xFFD96BA8),
    Color(0xFF8B5A2B),
    Color(0xFF6B6B6B),
    Color(0xFF2D2D2D),
  ];
}

TextStyle ppText(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = AppColors.textDark,
}) => GoogleFonts.poppins(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.35,
);

/// The main orange button, 52 px high.
class PpButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;

  const PpButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = PpColors.primary,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 52),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: ppText(
                15,
                weight: FontWeight.w700,
                color: Colors.white,
              ).copyWith(color: onPressed == null ? Colors.black45 : null),
            ),
          ),
        ],
      ),
    ),
  );
}

class PpOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  const PpOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: PpColors.primary,
        minimumSize: const Size(44, 52),
        side: const BorderSide(color: PpColors.primary, width: 1.5),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: ppText(
                14,
                weight: FontWeight.w600,
                color: PpColors.primary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A soft rounded section card.
class PpCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  const PpCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    // List tiles inside paint their ink on this, above the card's colour.
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// The round initial of who drew something.
class PpAvatar extends StatelessWidget {
  final String initial;
  final Color color;
  final double size;

  const PpAvatar({
    super.key,
    required this.initial,
    required this.color,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      initial.isEmpty ? '?' : initial.substring(0, 1).toUpperCase(),
      style: ppText(size * 0.5, weight: FontWeight.w700, color: Colors.white),
    ),
  );
}

AppBar ppAppBar(String title, {String? subtitle, List<Widget>? actions}) =>
    AppBar(
      backgroundColor: PpColors.page,
      surfaceTintColor: PpColors.page,
      elevation: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ppText(18, weight: FontWeight.w700)),
          if (subtitle != null)
            Text(subtitle, style: ppText(12, color: AppColors.textMedium)),
        ],
      ),
      actions: actions,
    );
