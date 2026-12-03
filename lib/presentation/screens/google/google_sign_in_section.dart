import 'dart:math' as math;

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/presentation/screens/google/link_password_sheet.dart';
import 'package:arunika_app/presentation/screens/widgets/error_dialog.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// True when this build and the backend both allow Google sign-in.
bool googleSignInAvailable() =>
    locator<FeatureFlagsNotifier>().googleLoginEnabled &&
    locator<GoogleIdTokenProvider>().isConfigured;

/// "Lanjutkan dengan Google" plus the "atau … dengan email" divider (PRD R1).
/// Renders nothing while the `google_login` flag is off or the build has no
/// Google client ID. Handles every outcome: Beranda, Lengkapi profil, or the
/// link-with-password sheet.
class GoogleSignInSection extends StatelessWidget {
  final String label;
  final String dividerText;

  /// Divider above the button instead of below (Lupa password shortcut).
  final bool dividerAbove;

  const GoogleSignInSection({
    super.key,
    this.label = 'Lanjutkan dengan Google',
    this.dividerText = 'atau masuk dengan email',
    this.dividerAbove = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: locator<FeatureFlagsNotifier>(),
      builder: (context, _) {
        if (!googleSignInAvailable()) return const SizedBox.shrink();
        return BlocProvider(
          create: (_) => locator<GoogleSignInCubit>(),
          child: _GoogleSignInBody(
            label: label,
            dividerText: dividerText,
            dividerAbove: dividerAbove,
          ),
        );
      },
    );
  }
}

class _GoogleSignInBody extends StatelessWidget {
  final String label;
  final String dividerText;
  final bool dividerAbove;

  const _GoogleSignInBody({
    required this.label,
    required this.dividerText,
    required this.dividerAbove,
  });

  @override
  Widget build(BuildContext context) {
    final divider = Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        children: [
          const Expanded(child: Divider(color: AppColors.lockGrey)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              dividerText,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textMedium,
              ),
            ),
          ),
          const Expanded(child: Divider(color: AppColors.lockGrey)),
        ],
      ),
    );
    return BlocListener<GoogleSignInCubit, GoogleSignInState>(
      listenWhen: (p, c) => p.status != c.status,
      listener: (context, state) async {
        final cubit = context.read<GoogleSignInCubit>();
        switch (state.status) {
          case GoogleSignInStatus.signedIn:
            context.go('/shell');
          case GoogleSignInStatus.needsProfile:
            final profile = state.profile!;
            cubit.dismiss();
            context.push('/complete-profile', extra: profile);
          case GoogleSignInStatus.needsPassword:
            await showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => BlocProvider.value(
                value: cubit,
                child: const LinkPasswordSheet(),
              ),
            );
            if (cubit.state.status == GoogleSignInStatus.needsPassword) {
              cubit.dismiss();
            }
          case GoogleSignInStatus.failed:
            final message = state.error ?? googleSignInFailedMessage;
            cubit.dismiss();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => AppErrorSheet(
                title: 'Oops!',
                message: message,
                onConfirm: () {},
              ),
            );
          case GoogleSignInStatus.idle:
          case GoogleSignInStatus.connecting:
            break;
        }
      },
      child: Column(
        children: [
          if (dividerAbove) divider,
          BlocBuilder<GoogleSignInCubit, GoogleSignInState>(
            buildWhen: (p, c) => p.isConnecting != c.isConnecting,
            builder: (context, state) => GoogleSignInButton(
              label: label,
              loading: state.isConnecting,
              onPressed: () => context.read<GoogleSignInCubit>().signIn(),
            ),
          ),
          if (!dividerAbove) divider,
        ],
      ),
    );
  }
}

/// Google-branded button: white, light border, the "G" mark (PRD R1.1).
/// While [loading] it shows a spinner and "Menghubungkan ke Google…" and
/// ignores taps (R1.2).
class GoogleSignInButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const GoogleSignInButton({
    super.key,
    required this.label,
    this.loading = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        key: const Key('google_sign_in_button'),
        onPressed: loading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.white,
          side: const BorderSide(color: Color(0xFF747775)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            else
              const SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(painter: GoogleLogoPainter()),
              ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                loading ? 'Menghubungkan ke Google…' : label,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(
                  color: const Color(0xFF1F1F1F),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four-colour Google "G".
class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = s * 0.2;
    final rect = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: (s - stroke) / 2,
    );
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = math.pi / 180;
    canvas.drawArc(rect, -40 * deg, -100 * deg, false, arc(const Color(0xFFEA4335)));
    canvas.drawArc(rect, -140 * deg, -90 * deg, false, arc(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 130 * deg, -90 * deg, false, arc(const Color(0xFF34A853)));
    canvas.drawArc(rect, 40 * deg, -40 * deg, false, arc(const Color(0xFF4285F4)));
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2 - stroke / 4, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
