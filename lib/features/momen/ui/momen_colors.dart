import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:flutter/material.dart';

/// Tag chip colours of the Momen Tumbuh design.
class MomenTagStyle {
  final String label;
  final Color bg;
  final Color ink;
  const MomenTagStyle(this.label, this.bg, this.ink);
}

abstract final class MomenColors {
  static const brand = Color(0xFFC8581A);
  static const lockBg = Color(0xFFEFE7DE);
  static const photoBg = Color(0xFFE4EFEA);
  static const photoInk = Color(0xFF4E7A68);
  static const letter = Color(0xFF6A3F8A);
  static const border = Color(0xFFE5DBD0);
  static const line = Color(0xFFEADFD3);
  static const warnBg = Color(0xFFFFF3D1);
  static const warnInk = Color(0xFF8A6400);
  static const ok = Color(0xFF1C6E45);

  static MomenTagStyle tag(MomentTag t) => switch (t) {
    MomentTag.milestone => const MomenTagStyle('Milestone', Color(0xFFDDF3F1), Color(0xFF0B6B64)),
    MomentTag.mpasi => const MomenTagStyle('MPASI pertama', Color(0xFFE6F2D8), Color(0xFF3F7A1F)),
    MomentTag.ukur => const MomenTagStyle('Pengukuran', Color(0xFFE3EEFA), Color(0xFF33506E)),
    MomentTag.bulanan => const MomenTagStyle('Foto bulanan', Color(0xFFFDEBDD), Color(0xFF9A4410)),
    MomentTag.tradisi => const MomenTagStyle('Tradisi', Color(0xFFFFF3D1), Color(0xFF8A6400)),
    MomentTag.bebas => const MomenTagStyle('Momen', Color(0xFFF3E7FA), Color(0xFF6A3F8A)),
  };
}
