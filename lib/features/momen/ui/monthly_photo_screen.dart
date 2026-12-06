import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/monthly_photo_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/share_card_screen.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// "Foto bulan ke-{n}" (design MtBulanan): camera with last month's photo as
/// an overlay, then the month strip and the comparison.
class MonthlyPhotoScreen extends StatefulWidget {
  final int monthN;
  const MonthlyPhotoScreen({super.key, required this.monthN});

  @override
  State<MonthlyPhotoScreen> createState() => _MonthlyPhotoScreenState();
}

class _MonthlyPhotoScreenState extends State<MonthlyPhotoScreen> {
  MonthlyPhotoCubit? _cubit;
  MomenChild? _child;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final child = await MomenChild.first();
    if (child == null || !mounted) return;
    final cubit = MonthlyPhotoCubit(
      monthN: widget.monthN,
      child: child,
      repo: locator<MomenRepository>(),
      store: locator<MomenMediaStore>(),
      keyring: locator<MomenKeyring>(),
      events: locator<MomenEventQueue>(),
    );
    await cubit.init();
    if (!mounted) return;
    setState(() {
      _child = child;
      _cubit = cubit;
    });
  }

  @override
  void dispose() {
    _cubit?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = _cubit;
    if (cubit == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return BlocProvider.value(
      value: cubit,
      child: BlocBuilder<MonthlyPhotoCubit, MonthlyState>(
        builder: (context, s) => s.step == MonthlyStep.cam
            ? _CameraStep(monthN: widget.monthN)
            : _ResultStep(monthN: widget.monthN, child: _child!),
      ),
    );
  }
}

class _CameraStep extends StatefulWidget {
  final int monthN;
  const _CameraStep({required this.monthN});

  @override
  State<_CameraStep> createState() => _CameraStepState();
}

class _CameraStepState extends State<_CameraStep> {
  CameraController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final cams = await availableCameras();
      final cam = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(cam, ResolutionPreset.high, enableAudio: false);
      await c.initialize();
      if (!mounted) return c.dispose();
      setState(() => _controller = c);
    } catch (_) {
      if (mounted) setState(() => _error = 'Kamera belum bisa dibuka. Izinkan kamera di pengaturan HP.');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<MonthlyPhotoCubit>().state;
    final cubit = context.read<MonthlyPhotoCubit>();
    final store = locator<MomenMediaStore>();
    final prevFile = s.previous == null ? null : store.fileFor(s.previous!);
    return Scaffold(
      backgroundColor: const Color(0xFF14110F),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _controller != null && _controller!.value.isInitialized
                  ? CameraPreview(_controller!)
                  : Center(child: _error != null ? Text(_error!, style: reportText(14, color: Colors.white)) : const CircularProgressIndicator()),
            ),
            if (prevFile != null)
              Positioned.fill(child: IgnorePointer(child: Opacity(opacity: s.overlay, child: Image.file(prevFile, fit: BoxFit.cover)))),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                  Expanded(
                    child: Column(
                      children: [
                        Text('Foto bulan ke-${widget.monthN}', style: reportText(16, color: Colors.white, weight: FontWeight.w700)),
                        Text('Samakan dengan garis bulan lalu', style: reportText(12, color: Colors.white70)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                children: [
                  if (s.previous != null) ...[
                    Text('Bayangan foto bulan ke-${widget.monthN - 1} · ${(s.overlay * 100).round()}%', style: reportText(12, color: Colors.white)),
                    Slider(value: s.overlay, onChanged: cubit.setOverlay, activeColor: MomenColors.brand),
                  ],
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final st in const [('angka', 'Angka'), ('bulan', 'Bulan'), ('polos', 'Polos'), ('teks', 'Teks')])
                        ChoiceChip(label: Text(st.$2), selected: s.sticker == st.$1, onSelected: (_) => cubit.setSticker(st.$1)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () async {
                      final c = _controller;
                      if (c == null || !c.value.isInitialized) return;
                      final x = await c.takePicture();
                      cubit.shoot(await x.readAsBytes());
                    },
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: MomenColors.brand, width: 5)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultStep extends StatefulWidget {
  final int monthN;
  final MomenChild child;
  const _ResultStep({required this.monthN, required this.child});

  @override
  State<_ResultStep> createState() => _ResultStepState();
}

class _ResultStepState extends State<_ResultStep> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _sizeFor(int month) {
    final growth = context.read<GrowthCubit?>();
    if (growth == null) return '—';
    final day = MomenAge.anniversary(widget.child.birth, month);
    final near = nearestMeasurement(growth.state.measurements, day);
    return near == null ? '—' : measurementSummary(near);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<MonthlyPhotoCubit>().state;
    final cubit = context.read<MonthlyPhotoCubit>();
    final name = widget.child.name;
    final n = widget.monthN;
    final store = locator<MomenMediaStore>();
    final prev = s.previous == null ? null : store.fileFor(s.previous!);
    Widget card(String label, Widget photo, String size) => Expanded(
      child: ReportCard(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            AspectRatio(aspectRatio: 3 / 4, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: photo)),
            const SizedBox(height: 6),
            Text(label, style: reportText(12, weight: FontWeight.w700)),
            Text(size, style: reportText(12, color: ReportColors.muted)),
          ],
        ),
      ),
    );
    return MomenPage(
      title: 'Lihat, $name tumbuh!',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 1; i <= n; i++)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: i == n ? MomenColors.brand : MomenColors.border, width: i == n ? 2 : 1),
                    ),
                    child: Text('$i bln', style: reportText(12, weight: i == n ? FontWeight.w700 : FontWeight.w500)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              card('Bulan ke-${n - 1}', prev != null ? Image.file(prev, fit: BoxFit.cover) : Container(color: MomenColors.photoBg), _sizeFor(n - 1)),
              const SizedBox(width: 10),
              card('Bulan ke-$n', s.shot != null ? Image.memory(s.shot!, fit: BoxFit.cover) : Container(color: MomenColors.photoBg), _sizeFor(n)),
            ],
          ),
          const SizedBox(height: 12),
          Text('Bulan ini $name…', style: reportText(14, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'sudah bisa…'),
          ),
          if (s.error != null) Text(s.error!, style: reportText(12, color: ReportColors.danger)),
          const SizedBox(height: 14),
          MomenButton('Simpan & buat kartu bulan ke-$n', onTap: s.saving ? null : () async {
            final nav = Navigator.of(context);
            final m = await cubit.save(note: _note.text);
            if (m == null || !context.mounted) return;
            final media = await locator<MomenRepository>().media(m.id);
            if (!context.mounted) return;
            nav.pushReplacement(
              MaterialPageRoute<void>(builder: (_) => ShareCardScreen.forMoment(m, widget.child, media)),
            );
          }),
          const SizedBox(height: 8),
          MomenButton('Simpan saja', primary: false, onTap: s.saving ? null : () async {
            final m = await cubit.save(note: _note.text);
            if (m != null && context.mounted) Navigator.of(context).pop();
          }),
          TextButton(onPressed: cubit.retake, child: const Text('Ulangi foto')),
        ],
      ),
    );
  }
}
