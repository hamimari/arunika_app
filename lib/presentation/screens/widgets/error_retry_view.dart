import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:flutter/material.dart';

/// The app's one "couldn't load" state: a white card with a no-connection
/// icon, [message] as its title, a [hint], a "Coba lagi" button and,
/// optionally, a way back ([onClose]).
///
/// Given a bounded height (a Scaffold body) it centres itself and scrolls
/// with large text; inside a list it is just the card, so a page can keep
/// its header above it.
class ErrorRetryView extends StatelessWidget {
  final String message;
  final String hint;
  final VoidCallback onRetry;
  final VoidCallback? onClose;
  final String closeLabel;

  const ErrorRetryView({
    super.key,
    required this.message,
    required this.onRetry,
    this.hint = AppStrings.loadErrorHint,
    this.onClose,
    this.closeLabel = AppStrings.back,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final card = _card();
        if (!constraints.hasBoundedHeight) {
          return Padding(padding: const EdgeInsets.only(top: 24), child: card);
        }
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: card,
          ),
        );
      },
    );
  }

  Widget _card() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              color: AppColors.ctaRustSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 42,
              color: AppColors.ctaRust,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.heading.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(hint, textAlign: TextAlign.center, style: AppTextStyles.body),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.ctaRust,
                foregroundColor: AppColors.white,
                elevation: 0,
                shape: shape,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                AppStrings.retry,
                style: AppTextStyles.subheading.copyWith(
                  color: AppColors.white,
                ),
              ),
            ),
          ),
          if (onClose != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onClose,
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: shape,
              ),
              child: Text(
                closeLabel,
                style: AppTextStyles.subheading.copyWith(
                  color: AppColors.ctaRust,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
