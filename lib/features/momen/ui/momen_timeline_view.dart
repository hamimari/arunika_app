import 'package:arunika_app/features/momen/bloc/moment_timeline_cubit.dart';
import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/ui/all_moments_screen.dart';
import 'package:arunika_app/features/momen/ui/map/moment_map_view.dart';
import 'package:arunika_app/features/momen/data/momen_year_map.dart';
import 'package:arunika_app/features/momen/ui/device_approval_sheet.dart';
import 'package:arunika_app/features/momen/ui/momen_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Tumbuh › Momen (design MtLinimasa).
class MomenTimelineView extends StatefulWidget {
  const MomenTimelineView({super.key});

  @override
  State<MomenTimelineView> createState() => _MomenTimelineViewState();
}

class _MomenTimelineViewState extends State<MomenTimelineView> {
  @override
  void initState() {
    super.initState();
    context.read<MomenSetupCubit>().init();
    context.read<MomentTimelineCubit>().load();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<MomenSetupCubit, MomenSetupState>(
    buildWhen: (a, b) => a.step != b.step,
    builder: (context, setup) {
      if (setup.step != MomenSetupStep.ready) return const MomenSetupScreen();
      return const DeviceApprovalListener(child: _Timeline());
    },
  );
}

class _Timeline extends StatelessWidget {
  const _Timeline();

  @override
  Widget build(BuildContext context) => BlocBuilder<MomentTimelineCubit, TimelineState>(
    builder: (context, s) {
      if (!s.loaded) return const Center(child: CircularProgressIndicator());
      final child = s.child;
      if (child == null) return const SizedBox.shrink();
      // Past year 8 the map stops and the list takes over (PRD R9.12).
      if (YearMap.beyondMaps(child.birth, DateTime.now())) return const AllMomentsList();
      return MomentMapView(timeline: s);
    },
  );
}
