import 'package:flutter/material.dart';

import '../ui/pp_theme.dart';

/// "Dunia 3D": the same flat map seen in perspective (design D8). The child
/// stays mounted when toggled, so nothing reloads.
class TiltView extends StatelessWidget {
  final bool enabled;
  final bool sky;
  final Widget child;

  const TiltView({
    super.key,
    required this.enabled,
    this.sky = false,
    required this.child,
  });

  static Matrix4 matrix() => Matrix4.identity()
    ..setEntry(3, 2, 0.0012)
    ..rotateX(0.80);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: enabled && sky
        ? const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [PpColors.skyTop, PpColors.skyBottom],
            ),
          )
        : const BoxDecoration(),
    child: Transform(
      key: const ValueKey('pp-tilt'),
      alignment: Alignment.bottomCenter,
      transform: enabled ? matrix() : Matrix4.identity(),
      child: child,
    ),
  );
}
