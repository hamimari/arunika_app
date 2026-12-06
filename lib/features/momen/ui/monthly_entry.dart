import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/ui/monthly_photo_screen.dart';
import 'package:flutter/material.dart';

/// Landing of the monthly push: picks the month the child just completed
/// (1-24) and shows the camera for it.
class MomenMonthlyEntry extends StatelessWidget {
  const MomenMonthlyEntry({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
    future: () async {
      final c = await MomenChild.first();
      if (c == null) return 1;
      return MomenAge.of(c.birth, MomenAge.day(DateTime.now())).months.clamp(1, 24);
    }(),
    builder: (context, snap) => snap.hasData
        ? MonthlyPhotoScreen(monthN: snap.data!)
        : const Scaffold(body: Center(child: CircularProgressIndicator())),
  );
}
