import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/data/models/response/nature_response.dart';
import 'package:flutter/material.dart';

/// The colours of each safety level. They rise with the danger, and the two
/// serious ones are warm enough to be noticed before anything else on screen.
class NatureSafetyColors {
  static Color background(String level) {
    switch (level) {
      case NatureSafety.poisonEat:
        return const Color(0xFFFDE4E0);
      case NatureSafety.noTouch:
        return const Color(0xFFFFE9D6);
      case NatureSafety.care:
        return const Color(0xFFFFF8E0);
      default:
        return const Color(0xFFE8F8EA);
    }
  }

  static Color border(String level) {
    switch (level) {
      case NatureSafety.poisonEat:
        return AppColors.discountRed;
      case NatureSafety.noTouch:
        return AppColors.ctaRust;
      case NatureSafety.care:
        return AppColors.accentGoldDark;
      default:
        return AppColors.successGreen;
    }
  }

  static IconData icon(String level) {
    switch (level) {
      case NatureSafety.poisonEat:
        return Icons.no_food_rounded;
      case NatureSafety.noTouch:
        return Icons.back_hand_rounded;
      case NatureSafety.care:
        return Icons.visibility_rounded;
      default:
        return Icons.check_circle_rounded;
    }
  }
}

/// The safety message, drawn above everything else on the answer screen.
///
/// It comes first because it is the part a child must take in: the name can
/// wait, "jangan dipegang" cannot. When the level means a grown-up should be
/// called, the first-aid note is shown with it rather than hidden behind a
/// tap.
class NatureSafetyBanner extends StatelessWidget {
  final NatureSafetyMessage safety;

  /// Shown next to the message while the warning is being read aloud.
  final bool speaking;
  final VoidCallback? onReplay;

  const NatureSafetyBanner({
    super.key,
    required this.safety,
    this.speaking = false,
    this.onReplay,
  });

  @override
  Widget build(BuildContext context) {
    final level = safety.level;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: NatureSafetyColors.background(level),
        border: Border.all(color: NatureSafetyColors.border(level), width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                NatureSafetyColors.icon(level),
                color: NatureSafetyColors.border(level),
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  safety.message,
                  key: const Key('nature-safety-message'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              if (safety.audioUrl.isNotEmpty && onReplay != null)
                IconButton(
                  key: const Key('nature-safety-replay'),
                  tooltip: 'Dengar lagi',
                  onPressed: onReplay,
                  icon: Icon(
                    speaking ? Icons.volume_up_rounded : Icons.replay_rounded,
                    color: NatureSafetyColors.border(level),
                  ),
                ),
            ],
          ),
          if (safety.needsGrownUp && safety.firstAid.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.medical_services_rounded,
                    size: 20,
                    color: AppColors.mediumBrown,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      safety.firstAid,
                      key: const Key('nature-first-aid'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
