import 'package:flutter/material.dart';

/// Switching layers: a 300 ms cross-fade, zooming 1.0 → 1.15 → 1.0 about the
/// door.
class LayerTransition extends StatefulWidget {
  final String layerId;

  /// The door, where the zoom is centred.
  final Alignment origin;
  final Widget child;

  const LayerTransition({
    super.key,
    required this.layerId,
    this.origin = Alignment.center,
    required this.child,
  });

  static const duration = Duration(milliseconds: 300);

  /// Scale at animation time [t] in 0..1.
  static double scaleAt(double t) => 1 + 0.15 * (1 - (2 * t - 1).abs());

  @override
  State<LayerTransition> createState() => _LayerTransitionState();
}

class _LayerTransitionState extends State<LayerTransition>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: LayerTransition.duration,
    value: 1,
  );

  @override
  void didUpdateWidget(LayerTransition old) {
    super.didUpdateWidget(old);
    if (old.layerId != widget.layerId) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Transform.scale(
      scale: LayerTransition.scaleAt(_controller.value),
      alignment: widget.origin,
      child: child,
    ),
    child: AnimatedSwitcher(
      duration: LayerTransition.duration,
      child: KeyedSubtree(
        key: ValueKey(widget.layerId),
        child: widget.child,
      ),
    ),
  );
}
