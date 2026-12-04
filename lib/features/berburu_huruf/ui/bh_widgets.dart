import 'dart:io';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/media/media_cache.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:flutter/material.dart';

/// A warm page with a back button and a two-line header.
class BhPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const BhPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                HurufBackButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppTextStyles.heading),
                      if (subtitle != null) Text(subtitle!, style: bhMuted()),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }
}

TextStyle bhMuted() =>
    AppTextStyles.caption.copyWith(color: AppColors.textMedium);

class BhCard extends StatelessWidget {
  final Widget child;
  final Color color;

  const BhCard({super.key, required this.child, this.color = AppColors.white});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(22),
    ),
    child: child,
  );
}

class BhButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final IconData? icon;

  const BhButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.primary = true,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: primary ? AppColors.ctaRust : AppColors.ctaRustSoft,
      foregroundColor: primary ? AppColors.white : AppColors.ctaRust,
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
    return icon == null
        ? FilledButton(style: style, onPressed: onPressed, child: Text(label))
        : FilledButton.icon(
            style: style,
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
          );
  }
}

/// The child's own photo, else the bank picture, else the word's letter.
class BhPicture extends StatelessWidget {
  final String? photoPath;
  final BhWord? word;
  final String letter;
  final double size;

  const BhPicture({
    super.key,
    this.photoPath,
    this.word,
    this.letter = '',
    this.size = 72,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Text(
        word?.letter ?? letter,
        style: AppTextStyles.displayLarge.copyWith(fontSize: size * 0.4),
      ),
    );
    final ImageProvider? image = photoPath != null
        ? FileImage(File(photoPath!))
        : (word?.imageUrl.isNotEmpty ?? false)
        ? MediaCache.image(word!.imageUrl)
        : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: size,
        height: size,
        color: AppColors.creamCard,
        child: image == null
            ? fallback
            : Image(
                image: image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
