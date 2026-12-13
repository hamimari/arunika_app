import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/storage/narration_speed_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

const _ink = Color(0xFF231A14);
const _inkSoft = Color(0xFF6E625A);
const _speedPill = Color(0xFFEFE7F7);
const _speedInk = Color(0xFF4E2A6B);
const _speedSelected = Color(0xFF6A3F8A);
const _trackIdle = Color(0xFFEDE3D8);
const _disabledIcon = Color(0xFFB9B0A8);

/// Glass of the controls that float over the picture.
const readerGlass = Color(0x8C14100D);
const _onGlassOff = Color(0x66FFFFFF);

/// The reader's sound player card: seek bar, speed choices, previous page,
/// play and next page. A page without narration only gets the page buttons.
class NarrationPlayer extends StatelessWidget {
  final bool hasAudio;
  final bool isPlaying;
  final VoidCallback onPlayPause;

  /// Null until the level is read from the device.
  final NarrationSpeed? speed;
  final ValueChanged<NarrationSpeed> onSpeed;

  /// Where the recording is and how long it is; zero until it is loaded.
  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;
  final ValueChanged<Duration> onSeek;

  /// Null when there is no page that way.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const NarrationPlayer({
    super.key,
    required this.hasAudio,
    required this.isPlaying,
    required this.onPlayPause,
    required this.speed,
    required this.onSpeed,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.onPrevious,
    required this.onNext,
  });

  // Speed choices and buttons side by side need this much room.
  static const _oneRowWidth = 308.0;

  @override
  Widget build(BuildContext context) {
    final previous = ReaderRoundButton(
      icon: Icons.skip_previous_outlined,
      semanticLabel: 'Halaman sebelumnya',
      onTap: onPrevious,
    );
    final next = ReaderRoundButton(
      icon: Icons.skip_next_outlined,
      semanticLabel: 'Halaman berikutnya',
      onTap: onNext,
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        previous,
        if (hasAudio) ...[
          const SizedBox(width: 4),
          ReaderPlayButton(isPlaying: isPlaying, onTap: onPlayPause),
          const SizedBox(width: 4),
        ] else
          const SizedBox(width: 16),
        next,
      ],
    );
    final speed = this.speed;
    final speeds = hasAudio && speed != null
        ? _SpeedChoices(selected: speed, onSelected: onSpeed)
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasAudio)
            NarrationSeekBar(
              position: position,
              duration: duration,
              rate: speed?.rate ?? 1,
              onSeek: onSeek,
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (speeds == null) return Center(child: buttons);
              if (constraints.maxWidth < _oneRowWidth) {
                return Column(
                  children: [speeds, const SizedBox(height: 6), buttons],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [speeds, buttons],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Elapsed time, draggable track and total time.
class NarrationSeekBar extends StatefulWidget {
  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;
  final double rate;
  final ValueChanged<Duration> onSeek;

  /// White, for the controls over the picture.
  final bool onPicture;

  const NarrationSeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.rate,
    required this.onSeek,
    this.onPicture = false,
  });

  @override
  State<NarrationSeekBar> createState() => _NarrationSeekBarState();
}

class _NarrationSeekBarState extends State<NarrationSeekBar> {
  // Milliseconds under the finger while dragging.
  double? _drag;

  // Times are how long listening takes, so they stretch at a slower speed.
  String _time(double mediaMs) {
    final seconds = (mediaMs / widget.rate / 1000).round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.position, widget.duration]),
      builder: (context, _) {
        final total = widget.duration.value.inMilliseconds.toDouble();
        final loaded = total > 0;
        final at = (_drag ?? widget.position.value.inMilliseconds.toDouble())
            .clamp(0.0, loaded ? total : 0.0);
        final style = GoogleFonts.poppins(
          fontSize: 11,
          color: widget.onPicture ? AppColors.white : _inkSoft,
          height: 1.2,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        final idle = widget.onPicture ? const Color(0x4DFFFFFF) : _trackIdle;
        return Row(
          children: [
            Text(_time(at), style: style),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 40,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: widget.onPicture ? 5 : 6,
                    activeTrackColor: widget.onPicture
                        ? AppColors.white
                        : AppColors.ctaRust,
                    inactiveTrackColor: idle,
                    disabledActiveTrackColor: idle,
                    disabledInactiveTrackColor: idle,
                    thumbColor: AppColors.white,
                    thumbShape: widget.onPicture
                        ? const RoundSliderThumbShape(
                            enabledThumbRadius: 7,
                            disabledThumbRadius: 7,
                            elevation: 0,
                            pressedElevation: 0,
                          )
                        : const _RingThumb(),
                    disabledThumbColor: _onGlassOff,
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    value: at,
                    max: loaded ? total : 1,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    semanticFormatterCallback: _time,
                    onChanged: loaded ? (v) => setState(() => _drag = v) : null,
                    onChangeEnd: (v) {
                      setState(() => _drag = null);
                      widget.onSeek(Duration(milliseconds: v.round()));
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(loaded ? _time(total) : '–:––', style: style),
          ],
        );
      },
    );
  }
}

/// White knob with an orange ring.
class _RingThumb extends SliderComponentShape {
  const _RingThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(18);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas.drawCircle(center, 8, Paint()..color = AppColors.white);
    context.canvas.drawCircle(
      center,
      7.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = enableAnimation.value > 0 ? AppColors.ctaRust : _disabledIcon,
    );
  }
}

class _SpeedChoices extends StatelessWidget {
  final NarrationSpeed selected;
  final ValueChanged<NarrationSpeed> onSelected;

  const _SpeedChoices({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _speedPill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final speed in NarrationSpeed.values)
            _choice(speed, speed == selected),
        ],
      ),
    );
  }

  Widget _choice(NarrationSpeed speed, bool isSelected) {
    final color = isSelected ? AppColors.white : _speedInk;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Kecepatan suara: ${speed.title} ${speed.label}',
      onTap: () => onSelected(speed),
      excludeSemantics: true,
      child: Material(
        color: isSelected ? _speedSelected : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => onSelected(speed),
          child: SizedBox(
            width: 46,
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              // Large text shrinks to stay inside the choice.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      speed.icon(selected: isSelected),
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                    ),
                    Text(
                      speed.label,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color,
                        height: 1.3,
                      ),
                    ),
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

class ReaderPlayButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  final double size;

  const ReaderPlayButton({
    super.key,
    required this.isPlaying,
    required this.onTap,
    this.size = 60,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isPlaying ? 'Jeda suara' : 'Putar suara',
      child: Material(
        color: AppColors.ctaRust,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: AppColors.ctaRust.withValues(alpha: 0.5),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: size * 0.57,
              color: AppColors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class ReaderRoundButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  /// Glass with a white icon, for the controls over the picture.
  final bool onPicture;
  final double size;
  final double iconSize;

  const ReaderRoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.onPicture = false,
    this.size = 46,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    final on = onPicture ? AppColors.white : _ink;
    final off = onPicture ? _onGlassOff : _disabledIcon;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: Material(
        color: onPicture ? readerGlass : AppColors.white,
        shape: const CircleBorder(),
        elevation: onPicture ? 0 : 2,
        shadowColor: _ink.withValues(alpha: 0.25),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, size: iconSize, color: onTap != null ? on : off),
          ),
        ),
      ),
    );
  }
}
