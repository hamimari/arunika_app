import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// What a toast tells.
enum ToastKind {
  /// Something was saved or done.
  success(
    background: Color(0xFFE6F2D8),
    foreground: Color(0xFF2F5E14),
    icon: 'assets/icons/more/ic_check_circle.svg',
  ),

  /// Something did not work, and what to do about it.
  error(
    background: Color(0xFFFDE4E0),
    foreground: Color(0xFFB3261E),
    icon: 'assets/icons/more/ic_info.svg',
  ),

  /// A neutral note.
  info(
    background: Color(0xFFE3EEFA),
    foreground: Color(0xFF33506E),
    icon: 'assets/icons/more/ic_info.svg',
  );

  final Color background;
  final Color foreground;
  final String icon;

  const ToastKind({
    required this.background,
    required this.foreground,
    required this.icon,
  });
}

/// A short message floating above the page, in the colours of the 2026
/// redesign: a soft tinted pill with an outline icon. Replaces any message
/// still showing.
void showAppToast(
  BuildContext context,
  String message, {
  ToastKind kind = ToastKind.success,
  Duration duration = const Duration(seconds: 3),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: ValueKey('toast-${kind.name}'),
        behavior: SnackBarBehavior.floating,
        duration: duration,
        elevation: 0,
        backgroundColor: kind.background,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: kind.foreground.withValues(alpha: 0.18)),
        ),
        content: Row(
          children: [
            SvgPicture.asset(
              kind.icon,
              width: 22,
              height: 22,
              excludeFromSemantics: true,
              colorFilter: ColorFilter.mode(kind.foreground, BlendMode.srcIn),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: kind.foreground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
