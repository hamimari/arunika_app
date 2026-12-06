import 'dart:io';

import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';

/// Page with a back arrow and a title, on the cream canvas.
class MomenPage extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  final Color? background;
  final EdgeInsets padding;

  const MomenPage({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.background,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 24),
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background ?? ReportColors.page,
    appBar: AppBar(
      backgroundColor: background ?? ReportColors.page,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: ReportColors.ink),
      title: Text(title, style: reportText(17, weight: FontWeight.w700)),
      actions: actions,
    ),
    body: SafeArea(
      child: SingleChildScrollView(padding: padding, child: child),
    ),
  );
}

class MomenButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary;
  final Color? color;

  const MomenButton(
    this.label, {
    super.key,
    this.onTap,
    this.icon,
    this.primary = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary ? (color ?? MomenColors.brand) : Colors.white;
    final fg = primary ? Colors.white : (color ?? ReportColors.ink);
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        elevation: primary ? 0 : 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            height: 52,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: primary
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(color: Color(0x143C2814), blurRadius: 8, offset: Offset(0, 2)),
                    ],
                  ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: reportText(14, color: fg, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TagChip extends StatelessWidget {
  final MomentTag tag;
  const TagChip(this.tag, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = MomenColors.tag(tag);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(999)),
      child: Text(s.label, style: reportText(11, color: s.ink, weight: FontWeight.w700)),
    );
  }
}

class MomenSwitchRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const MomenSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: reportText(14, weight: FontWeight.w600)),
              if (subtitle != null)
                Text(subtitle!, style: reportText(12, color: ReportColors.muted)),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: MomenColors.brand,
        ),
      ],
    ),
  );
}

/// A rounded section label such as "UNDUH".
class MomenLabel extends StatelessWidget {
  final String text;
  const MomenLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      text,
      style: reportText(13, color: ReportColors.muted, weight: FontWeight.w700),
    ),
  );
}

/// The photo tile of an entry; a tinted placeholder when there is no file.
class MomenPhotoTile extends StatelessWidget {
  final File? file;
  final String label;
  final bool locked;
  final bool video;
  final double aspect;

  const MomenPhotoTile({
    super.key,
    this.file,
    this.label = '',
    this.locked = false,
    this.video = false,
    this.aspect = 4 / 3,
  });

  @override
  Widget build(BuildContext context) {
    final showFile = file != null && !locked && !video;
    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showFile)
            Image.file(file!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _tint())
          else
            _tint(),
          if (locked)
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xB8231F1C),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text('Terkunci', style: reportText(11, color: Colors.white, weight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tint() => Container(
    color: MomenColors.photoBg,
    alignment: Alignment.center,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: Icon(
            video ? Icons.play_circle_outline : Icons.image_outlined,
            size: 36,
            color: MomenColors.photoInk,
          ),
        ),
        if (label.isNotEmpty)
          Positioned(
            left: 10,
            bottom: 8,
            child: Text(label, style: reportText(11, color: MomenColors.photoInk)),
          ),
      ],
    ),
  );
}

/// "2 jam lalu" style relative time in Indonesian.
String relativeAgo(DateTime t, [DateTime? now]) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} menit lalu';
  if (d.inHours < 24) return '${d.inHours} jam lalu';
  return '${d.inDays} hari lalu';
}

String formatBytes(int b) {
  if (b >= 1024 * 1024 * 1024) return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} GB';
  if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).round()} MB';
  return '${(b / 1024).round()} KB';
}

void momenSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
