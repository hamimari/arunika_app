import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:arunika_app/presentation/screens/dongeng/detail/narration_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

const _speedPurple = Color(0xFF6A3F8A);
const _menuColor = Color(0xEB1F1B1E);

/// The controls along the bottom of the full-screen picture: previous page,
/// play, next page, seek bar and the speed button with its menu. A page
/// without narration only gets the page buttons.
class FullScreenControls extends StatelessWidget {
  final bool hasAudio;
  final bool isPlaying;
  final VoidCallback onPlayPause;

  /// Null until the level is read from the device.
  final NarrationSpeed? speed;
  final ValueChanged<NarrationSpeed> onSpeed;
  final bool speedMenuOpen;
  final VoidCallback onToggleSpeedMenu;

  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;
  final ValueChanged<Duration> onSeek;

  /// Null when there is no page that way.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const FullScreenControls({
    super.key,
    required this.hasAudio,
    required this.isPlaying,
    required this.onPlayPause,
    required this.speed,
    required this.onSpeed,
    required this.speedMenuOpen,
    required this.onToggleSpeedMenu,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final speed = this.speed;
    final previous = ReaderRoundButton(
      icon: Icons.skip_previous_outlined,
      semanticLabel: 'Halaman sebelumnya',
      onTap: onPrevious,
      onPicture: true,
      size: 44,
    );
    final next = ReaderRoundButton(
      icon: Icons.skip_next_outlined,
      semanticLabel: 'Halaman berikutnya',
      onTap: onNext,
      onPicture: true,
      size: 44,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (hasAudio && speed != null && speedMenuOpen) ...[
          _SpeedMenu(selected: speed, onSelected: onSpeed),
          const SizedBox(height: 10),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            previous,
            if (hasAudio) ...[
              const SizedBox(width: 8),
              ReaderPlayButton(
                isPlaying: isPlaying,
                onTap: onPlayPause,
                size: 56,
              ),
              const SizedBox(width: 8),
            ] else
              const SizedBox(width: 16),
            next,
            if (hasAudio) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: readerGlass,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: NarrationSeekBar(
                    position: position,
                    duration: duration,
                    rate: speed?.rate ?? 1,
                    onSeek: onSeek,
                    onPicture: true,
                  ),
                ),
              ),
              if (speed != null) ...[
                const SizedBox(width: 12),
                _SpeedButton(speed: speed, onTap: onToggleSpeedMenu),
              ],
            ],
          ],
        ),
      ],
    );
  }
}

/// How far the narration is, along the bottom edge while the controls are
/// hidden. Nothing until the recording is loaded.
class NarrationProgressLine extends StatelessWidget {
  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;

  const NarrationProgressLine({
    super.key,
    required this.position,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([position, duration]),
        builder: (context, _) {
          final total = duration.value.inMilliseconds;
          final done = total > 0
              ? (position.value.inMilliseconds / total).clamp(0.0, 1.0)
              : 0.0;
          return ColoredBox(
            color: const Color(0x66FFFFFF),
            child: SizedBox(
              height: 4,
              width: double.infinity,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: done,
                child: const ColoredBox(color: AppColors.ctaRust),
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _speedIcon(NarrationSpeed speed, {required bool selected}) =>
    SvgPicture.asset(
      speed.icon(selected: selected),
      width: 22,
      height: 22,
      colorFilter: const ColorFilter.mode(AppColors.white, BlendMode.srcIn),
    );

TextStyle _onDark(double size, {FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: AppColors.white,
      height: 1.3,
    );

class _SpeedButton extends StatelessWidget {
  final NarrationSpeed speed;
  final VoidCallback onTap;

  const _SpeedButton({required this.speed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey('speed-button'),
      button: true,
      label: 'Kecepatan suara ${speed.title} ${speed.label}, ganti',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: _speedPurple,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: SizedBox(
            width: 68,
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              // Large text shrinks to stay inside the button.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _speedIcon(speed, selected: true),
                    const SizedBox(width: 4),
                    Text(speed.label, style: _onDark(13)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeedMenu extends StatelessWidget {
  final NarrationSpeed selected;
  final ValueChanged<NarrationSpeed> onSelected;

  const _SpeedMenu({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('speed-menu'),
      width: 226,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _menuColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final speed in NarrationSpeed.values) ...[
            if (speed != NarrationSpeed.values.first) const SizedBox(height: 4),
            _item(speed, speed == selected),
          ],
        ],
      ),
    );
  }

  Widget _item(NarrationSpeed speed, bool isSelected) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Kecepatan suara: ${speed.title} ${speed.label}',
      onTap: () => onSelected(speed),
      excludeSemantics: true,
      child: Material(
        color: isSelected ? _speedPurple : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelected(speed),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _speedIcon(speed, selected: isSelected),
                  const SizedBox(width: 12),
                  Expanded(child: Text(speed.title, style: _onDark(14))),
                  Text(
                    speed.label,
                    style: _onDark(13, weight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
