import 'package:arunika_app/features/momen/data/momen_view_prefs.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';

/// `Linimasa | Peta`: two views of the same moments (PRD R9.1).
class MomenViewSwitch extends StatefulWidget {
  final int total;
  final Widget map;
  final Widget timeline;
  const MomenViewSwitch({super.key, required this.total, required this.map, required this.timeline});

  @override
  State<MomenViewSwitch> createState() => _MomenViewSwitchState();
}

class _MomenViewSwitchState extends State<MomenViewSwitch> {
  MomenView? _view;

  @override
  void initState() {
    super.initState();
    MomenViewPrefs.load().then((v) {
      if (mounted) setState(() => _view = v);
    });
  }

  void _choose(MomenView v) {
    setState(() => _view = v);
    MomenViewPrefs.save(v);
  }

  Widget _tab(MomenView v, String label, IconData icon) {
    final selected = _view == v;
    final ink = selected ? Colors.white : ReportColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _choose(v),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: selected ? const Color(0xFF231F1C) : null, borderRadius: BorderRadius.circular(999)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
              Text(label, style: reportText(13, color: ink, weight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    if (view == null) return const SizedBox.shrink();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: const Color(0xFFEFE7DE), borderRadius: BorderRadius.circular(999)),
                child: Row(
                  children: [
                    _tab(MomenView.timeline, 'Linimasa', Icons.list),
                    _tab(MomenView.map, 'Peta', Icons.map_outlined),
                  ],
                ),
              ),
              const Spacer(),
              Text('${widget.total} momen', style: reportText(12, color: ReportColors.muted)),
            ],
          ),
        ),
        Expanded(child: view == MomenView.map ? widget.map : widget.timeline),
      ],
    );
  }
}
