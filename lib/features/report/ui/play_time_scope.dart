import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/report/data/play_time_tracker.dart';
import 'package:flutter/widgets.dart';

/// Counts the time its child is on screen as play of [feature].
class PlayTimeScope extends StatefulWidget {
  final String feature;
  final Widget child;
  final PlayTimeTracker? tracker;

  const PlayTimeScope({
    super.key,
    required this.feature,
    required this.child,
    this.tracker,
  });

  @override
  State<PlayTimeScope> createState() => _PlayTimeScopeState();
}

class _PlayTimeScopeState extends State<PlayTimeScope> {
  PlayTimeTracker? _tracker;

  @override
  void initState() {
    super.initState();
    _tracker =
        widget.tracker ??
        (locator.isRegistered<PlayTimeTracker>()
            ? locator<PlayTimeTracker>()
            : null);
    _tracker?.enter(widget.feature);
  }

  @override
  void dispose() {
    _tracker?.exit(widget.feature);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
