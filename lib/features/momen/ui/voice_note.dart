import 'dart:async';
import 'dart:io';

import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

String mmss(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Records up to one minute (AAC `.m4a`), plays it back and deletes it.
class VoiceRecorderField extends StatefulWidget {
  final String path;
  final File? current;
  final int currentMs;
  final Future<void> Function(File file, int durationMs) onRecorded;
  final VoidCallback onDelete;

  const VoiceRecorderField({
    super.key,
    required this.path,
    required this.current,
    required this.currentMs,
    required this.onRecorded,
    required this.onDelete,
  });

  @override
  State<VoiceRecorderField> createState() => _VoiceRecorderFieldState();
}

class _VoiceRecorderFieldState extends State<VoiceRecorderField> {
  static const maxSeconds = 60;
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  Timer? _timer;
  DateTime? _startedAt;
  int _elapsed = 0;
  bool _recording = false;
  bool _playing = false;

  @override
  void dispose() {
    _timer?.cancel();
    _rec.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await _rec.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Izinkan mikrofon di pengaturan HP untuk merekam suara.')),
        );
      }
      return;
    }
    await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: widget.path);
    _startedAt = DateTime.now();
    setState(() {
      _recording = true;
      _elapsed = 0;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _elapsed = t.tick);
      if (t.tick >= maxSeconds) _stop();
    });
  }

  Future<void> _stop() async {
    _timer?.cancel();
    final path = await _rec.stop();
    final ms = DateTime.now().difference(_startedAt ?? DateTime.now()).inMilliseconds.clamp(0, maxSeconds * 1000);
    setState(() => _recording = false);
    if (path != null) await widget.onRecorded(File(path), ms);
  }

  Future<void> _play() async {
    final f = widget.current;
    if (f == null) return;
    if (_playing) {
      await _player.stop();
      setState(() => _playing = false);
      return;
    }
    await _player.setFilePath(f.path);
    setState(() => _playing = true);
    await _player.play();
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final has = widget.current != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MomenColors.border),
      ),
      child: Row(
        children: [
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: _recording ? ReportColors.danger : MomenColors.brand),
            onPressed: _recording ? _stop : (has ? _play : _start),
            icon: Icon(_recording ? Icons.stop : (has ? (_playing ? Icons.stop : Icons.play_arrow) : Icons.mic), color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _recording
                  ? 'Merekam… ${mmss(_elapsed * 1000)}'
                  : has
                  ? 'Rekaman ${mmss(widget.currentMs)}'
                  : 'Ketuk untuk merekam',
              style: reportText(13, weight: FontWeight.w600),
            ),
          ),
          if (has && !_recording)
            IconButton(onPressed: widget.onDelete, icon: const Icon(Icons.delete_outline, color: ReportColors.muted)),
        ],
      ),
    );
  }
}

/// Plays a stored voice note on the detail page ("0:24").
class VoicePlayer extends StatefulWidget {
  final File file;
  final int durationMs;
  const VoicePlayer({super.key, required this.file, required this.durationMs});

  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  final _player = AudioPlayer();
  bool _playing = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: MomenColors.brand),
          icon: Icon(_playing ? Icons.stop : Icons.play_arrow, color: Colors.white),
          onPressed: () async {
            if (_playing) {
              await _player.stop();
              setState(() => _playing = false);
              return;
            }
            await _player.setFilePath(widget.file.path);
            setState(() => _playing = true);
            await _player.play();
            if (mounted) setState(() => _playing = false);
          },
        ),
        const SizedBox(width: 10),
        Text(mmss(widget.durationMs), style: reportText(14, weight: FontWeight.w600)),
      ],
    ),
  );
}
