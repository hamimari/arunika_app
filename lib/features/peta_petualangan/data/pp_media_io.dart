// just_audio marks custom sources experimental; they are the way to play
// decrypted bytes without writing them to disk.
// ignore_for_file: experimental_member_use
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Plays clue audio.
abstract class PpAudio {
  Future<void> playFile(String path);

  /// Plays decrypted bytes without writing them to disk.
  Future<void> playBytes(Uint8List bytes);
  Future<void> stop();
  Future<void> dispose();
}

class JustPpAudio implements PpAudio {
  AudioPlayer? _player;

  AudioPlayer get _audio => _player ??= AudioPlayer();

  @override
  Future<void> playFile(String path) async {
    await _audio.stop();
    await _audio.setFilePath(path);
    await _audio.play();
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    await _audio.stop();
    await _audio.setAudioSource(_BytesSource(bytes));
    await _audio.play();
  }

  @override
  Future<void> stop() async => _player?.stop();

  @override
  Future<void> dispose() async => _player?.dispose();
}

class _BytesSource extends StreamAudioSource {
  final Uint8List bytes;

  _BytesSource(this.bytes);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final from = start ?? 0;
    final to = end ?? bytes.length;
    return StreamAudioResponse(
      sourceLength: bytes.length,
      contentLength: to - from,
      offset: from,
      stream: Stream.value(Uint8List.sublistView(bytes, from, to)),
      contentType: 'audio/aac',
    );
  }
}

/// Records a parent's voice clue.
abstract class PpRecorder {
  /// False when the microphone is not allowed.
  Future<bool> start();

  /// The recording as ADTS AAC, held in memory only.
  Future<Uint8List?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

class DevicePpRecorder implements PpRecorder {
  /// Mono AAC-LC, small enough for the 200 KiB upload cap (D-VOICE). In
  /// stream mode Android frames it as ADTS, the only form the server takes;
  /// recording to a file would give MP4 instead.
  static const config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 32000,
    sampleRate: 16000,
    numChannels: 1,
  );

  final AudioRecorder Function() _create;
  AudioRecorder? _recorder;
  BytesBuilder? _bytes;
  Future<void>? _done;

  DevicePpRecorder({AudioRecorder Function()? create})
    : _create = create ?? AudioRecorder.new;

  AudioRecorder get _device => _recorder ??= _create();

  @override
  Future<bool> start() async {
    if (!await _device.hasPermission()) return false;
    final bytes = _bytes = BytesBuilder(copy: false);
    final stream = await _device.startStream(config);
    // Kept in memory only: the recording never touches the disk.
    _done = stream.forEach(bytes.add);
    return true;
  }

  @override
  Future<Uint8List?> stop() async {
    final bytes = _bytes;
    if (bytes == null) return null;
    await _device.stop();
    await _done;
    _bytes = null;
    return bytes.isEmpty ? null : bytes.takeBytes();
  }

  @override
  Future<void> cancel() async {
    _bytes = null;
    await _recorder?.cancel();
  }

  @override
  Future<void> dispose() async => _recorder?.dispose();
}

/// The phone's Indonesian voice for prompts and typed clues; nothing leaves
/// the phone. Without it, text is shown only (design G9).
abstract class PpTts {
  Future<bool> available();
  Future<void> speak(String text);
  Future<void> stop();
}

class DevicePpTts implements PpTts {
  static const language = 'id-ID';

  final FlutterTts Function() _create;
  FlutterTts? _tts;
  bool? _available;

  DevicePpTts({FlutterTts Function()? create})
    : _create = create ?? FlutterTts.new;

  @override
  Future<bool> available() async {
    if (_available != null) return _available!;
    try {
      final tts = _tts ??= _create();
      final ok = await tts.isLanguageAvailable(language) == true;
      if (ok) await tts.setLanguage(language);
      return _available = ok;
    } catch (_) {
      return _available = false;
    }
  }

  @override
  Future<void> speak(String text) async {
    if (!await available()) return;
    try {
      await _tts!.stop();
      await _tts!.speak(text);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}
