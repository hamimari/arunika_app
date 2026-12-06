import 'dart:io';

import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:flutter/material.dart';

enum CardShape {
  sq(1080, 1080, 'Persegi · Chat'),
  port(1080, 1350, '4:5 · Feed'),
  tall(1080, 1920, '9:16 · Story / TikTok');

  final int width;
  final int height;
  final String label;
  const CardShape(this.width, this.height, this.label);

  /// Logical size of the card; rendered at `width / 360` pixel ratio.
  Size get logical => Size(360, 360 * height / width);
  double get pixelRatio => width / 360;
}

/// The share card: a pure widget so it can be drawn on screen and rendered
/// off-screen to a JPEG (design D10). Never prints a full name, a birth date
/// or a location.
class ShareCard extends StatelessWidget {
  final Size size;
  final MomenTheme theme;
  final File? photo;
  final String nameLine;
  final String title;
  final String? sizeLine;
  final String? sticker;

  /// Month number for the "5 / BULAN" badge of monthly moments.
  final int? monthBadge;
  final String? illustrationUrl;

  const ShareCard({
    super.key,
    required this.size,
    required this.theme,
    this.photo,
    required this.nameLine,
    required this.title,
    this.sizeLine,
    this.sticker,
    this.monthBadge,
    this.illustrationUrl,
  });

  @override
  Widget build(BuildContext context) {
    final tall = size.height > size.width * 1.3;
    final ink = theme.ink;
    return SizedBox(
      width: size.width,
      height: size.height,
      child: DecoratedBox(
        decoration: BoxDecoration(color: theme.bg),
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, tall ? 48 : 24, 24, tall ? 40 : 20),
          child: DefaultTextStyle(
            style: TextStyle(color: ink, fontFamily: 'Poppins', decoration: TextDecoration.none),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (monthBadge != null)
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(color: theme.accent, borderRadius: BorderRadius.circular(18)),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$monthBadge', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, height: 1)),
                            const Text('BULAN', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      )
                    else if (illustrationUrl != null)
                      SizedBox(width: 56, height: 56, child: Image.network(illustrationUrl!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()))
                    else if (sticker != null)
                      Text(sticker!, style: const TextStyle(fontSize: 36)),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox.expand(
                      child: photo != null
                          ? Image.file(photo!, fit: BoxFit.cover)
                          : Container(
                              color: theme.accent.withValues(alpha: 0.12),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                title,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: ink),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (photo != null) Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text(nameLine, style: TextStyle(fontSize: 14, color: ink.withValues(alpha: 0.75), fontWeight: FontWeight.w600)),
                if (sizeLine != null) Text(sizeLine!, style: TextStyle(fontSize: 13, color: ink.withValues(alpha: 0.75))),
                const SizedBox(height: 12),
                Text('dibuat dengan arunika', style: TextStyle(fontSize: 11, color: theme.accent, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
