import 'package:flutter/material.dart';

/// Design tokens of the parent report canvas.
abstract final class ReportColors {
  static const page = Color(0xFFFBF6F0);
  static const ink = Color(0xFF231F1C);
  static const muted = Color(0xFF6B6158);
  static const segmentBg = Color(0xFFEFE7DE);
  static const weeklyBg = Color(0xFFFFF3D1);
  static const weeklyLabel = Color(0xFF6B5320);
  static const weeklyText = Color(0xFF4A3A10);
  static const hurufTint = Color(0xFFDDF3F1);
  static const hurufInk = Color(0xFF0B6B64);
  static const hurufLabel = Color(0xFF2C5A56);
  static const angkaTint = Color(0xFFE3EEFA);
  static const angkaInk = Color(0xFF33506E);
  static const peach = Color(0xFFFDEBDD);
  static const peachText = Color(0xFF6B4A33);
  static const lockBg = Color(0xFFFDEBDD);
  static const lockText = Color(0xFF9A4410);
  static const track = Color(0xFFF1EBE4);
  static const tipText = Color(0xFF4A423C);
  static const tipLocked = Color(0xFF9A8E83);
  static const strong = Color(0xFF1C8A55);
  static const strongText = Color(0xFFFFFFFF);
  static const nearly = Color(0xFFF4B63F);
  static const nearlyText = Color(0xFF3A2A00);
  static const practice = Color(0xFFEFEAE4);
  static const practiceText = Color(0xFF857A70);
  static const practiceSwatch = Color(0xFFE6DDD3);
  static const goalDone = Color(0xFF1C8A55);
  static const goalProgress = Color(0xFFC8901A);
  static const goalNone = Color(0xFFB9AFA4);
  static const link = Color(0xFFB8520F);
  static const danger = Color(0xFFB3261E);

  static const shadow = [
    BoxShadow(color: Color(0x143C2814), blurRadius: 18, offset: Offset(0, 6)),
  ];
}
