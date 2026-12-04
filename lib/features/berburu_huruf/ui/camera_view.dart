import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// The back camera with a shutter. Audio is never recorded.
class CameraView extends StatefulWidget {
  final void Function(String path) onPhoto;

  const CameraView({super.key, required this.onPhoto});

  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> with WidgetsBindingObserver {
  CameraController? _controller;
  bool _failed = false;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      final controller = CameraController(
        cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        ),
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return controller.dispose();
      setState(() => _controller = controller);
    } catch (e) {
      AppLogger.warning('Camera unavailable', name: 'Berburu', error: e);
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
      setState(() => _controller = null);
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _start();
    }
  }

  Future<void> _shoot() async {
    final controller = _controller;
    if (controller == null || _taking) return;
    _taking = true;
    try {
      final photo = await controller.takePicture();
      widget.onPhoto(photo.path);
    } catch (e) {
      AppLogger.warning('Photo failed', name: 'Berburu', error: e);
    } finally {
      _taking = false;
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
    if (_failed) {
      return const Center(
        child: Text(
          'Kamera tidak bisa dibuka.\nIzinkan kamera di pengaturan HP.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(child: CameraPreview(controller)),
        Center(
          child: FractionallySizedBox(
            widthFactor: 0.72,
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 32,
          left: 0,
          right: 0,
          child: Center(
            child: Semantics(
              button: true,
              label: 'Ambil foto',
              child: GestureDetector(
                onTap: _shoot,
                child: const CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
