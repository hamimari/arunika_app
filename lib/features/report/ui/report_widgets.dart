import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:flutter/material.dart';

TextStyle reportText(
  double size, {
  Color color = ReportColors.ink,
  FontWeight weight = FontWeight.w400,
}) => AppTextStyles.body.copyWith(
  fontSize: size,
  color: color,
  fontWeight: weight,
);

class ReportCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsets padding;
  final bool shadow;

  const ReportCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.radius = 22,
    this.padding = const EdgeInsets.all(16),
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadow ? ReportColors.shadow : null,
    ),
    child: child,
  );
}

/// A number over its label.
class ReportTile extends StatelessWidget {
  final String value;
  final String unit;
  final String label;
  final Color color;
  final Color labelColor;
  final double valueSize;

  const ReportTile({
    super.key,
    required this.value,
    required this.label,
    required this.color,
    required this.labelColor,
    this.unit = '',
    this.valueSize = 22,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: value,
              style: reportText(valueSize, weight: FontWeight.w700),
              children: [TextSpan(text: unit, style: reportText(13))],
            ),
          ),
          Text(label, style: reportText(12, color: labelColor)),
        ],
      ),
    ),
  );
}

/// "**what** is in Akses Premium", with a button when [button] is set.
class ReportLockCard extends StatelessWidget {
  final String bold;
  final VoidCallback onTap;
  final bool button;

  const ReportLockCard({
    super.key,
    required this.bold,
    required this.onTap,
    this.button = true,
  });

  @override
  Widget build(BuildContext context) {
    final card = ReportCard(
      color: ReportColors.lockBg,
      radius: button ? 22 : 18,
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 20,
                color: ReportColors.lockText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: reportText(13, color: ReportColors.lockText),
                    children: [
                      TextSpan(
                        text: bold,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: AppStrings.reportInPremium),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (button) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFC85A1A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onTap,
                child: Text(
                  AppStrings.reportSeePremium,
                  style: AppTextStyles.button.copyWith(color: Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return button ? card : InkWell(onTap: onTap, child: card);
  }
}
