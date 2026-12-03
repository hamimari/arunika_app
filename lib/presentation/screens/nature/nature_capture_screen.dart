import 'dart:typed_data';

import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/presentation/screens/nature/nature_gate_screens.dart';
import 'package:arunika_app/presentation/screens/nature/nature_result_screen.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The camera screen, and the one place that decides which Tanya Alam screen
/// is on top.
///
/// The camera is only started once the config says the child may take a photo:
/// a locked or unaccepted state never opens it, so the lens is not pointed at
/// anything we are not allowed to send.
class NatureCaptureScreen extends StatefulWidget {
  final VoidCallback onAskGrownUp;
  final VoidCallback onOpenJournal;
  final VoidCallback? onReadTerms;

  const NatureCaptureScreen({
    super.key,
    required this.onAskGrownUp,
    required this.onOpenJournal,
    this.onReadTerms,
  });

  @override
  State<NatureCaptureScreen> createState() => _NatureCaptureScreenState();
}

class _NatureCaptureScreenState extends State<NatureCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<NatureCubit>().load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null) return;
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    if (_starting || _controller != null) return;
    _starting = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error, stack) {
      AppLogger.error('nature camera failed', error: error, stackTrace: stack);
    } finally {
      _starting = false;
    }
  }

  Future<void> _take() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final cubit = context.read<NatureCubit>();
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      await cubit.submitPhoto(Uint8List.fromList(bytes), path: file.path);
    } catch (error, stack) {
      AppLogger.error('nature capture failed', error: error, stackTrace: stack);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<NatureCubit, NatureState>(
      listener: (context, state) {
        if (state.stage == NatureStage.ready) {
          _startCamera();
        }
      },
      builder: (context, state) {
        if (state.stage == NatureStage.answered && state.answer != null) {
          return NatureResultScreen(
            answer: state.answer!,
            onAgain: context.read<NatureCubit>().again,
          );
        }
        return natureStageScreen(
          stage: state.stage,
          camera: _camera(state),
          locked: () => NatureLockedPreview(onAskGrownUp: widget.onAskGrownUp),
          terms: () => NatureTermsScreen(
            termsVersion: state.config?.termsVersion ?? '',
            // Already a subscriber but the acceptance is gone: the terms
            // moved on, so the screen says so rather than looking like a
            // first run.
            reAccept:
                state.config?.consentAccepted == false &&
                (state.config?.purchased ?? false) &&
                state.block == null,
            onAccept: context.read<NatureCubit>().acceptTerms,
            onCancel: () => Navigator.of(context).maybePop(),
            onReadTerms: widget.onReadTerms,
          ),
          refused: () => NatureRefusedScreen(
            reason: state.refusal ?? '',
            onRetake: context.read<NatureCubit>().again,
          ),
          quota: () => NatureQuotaScreen(
            dailyLimit: state.config?.dailyLimit ?? 0,
            onJournal: widget.onOpenJournal,
          ),
          error: () => _error(context),
        );
      },
    );
  }

  Widget _error(BuildContext context) => Scaffold(
    backgroundColor: AppColors.creamBackground,
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Belum bisa menyambung. Coba lagi sebentar ya.',
              key: Key('nature-error-message'),
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('nature-retry'),
              onPressed: context.read<NatureCubit>().load,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _camera(NatureState state) {
    final controller = _controller;
    final working = state.stage == NatureStage.working;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: controller == null || !controller.value.isInitialized
                  ? const ColoredBox(color: Colors.black)
                  : CameraPreview(controller),
            ),
            Positioned(
              top: 12,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Sisa ${state.remainingToday} foto hari ini',
                  key: const Key('nature-remaining'),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 32,
              child: Center(
                child: working
                    ? const CircularProgressIndicator(color: Colors.white)
                    : FloatingActionButton.large(
                        key: const Key('nature-shutter'),
                        heroTag: 'nature-shutter',
                        onPressed: _take,
                        backgroundColor: AppColors.primaryOrange,
                        child: const Icon(Icons.camera_alt_rounded, size: 36),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
