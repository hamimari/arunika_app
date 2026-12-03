import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:just_audio/just_audio.dart';

/// Plays the recorded lines of an answer.
///
/// It is an interface so the screens can be tested without an audio device,
/// and because what matters is testable: the warning is played first and
/// alone, and a line with no recording is not played at all. The backend
/// leaves the URL out when a recording no longer matches its words, and
/// reading the wrong words aloud would be worse than silence.
///
/// There is no prefetch: one player cannot hold a second recording ready
/// without dropping what it is playing, and a recording fetched into another
/// player is not reused by this one. The warning therefore starts as soon as
/// its own fetch finishes.
abstract class NatureAudio {
  factory NatureAudio() = JustAudioNature;

  bool get playing;

  /// Plays one line. Returns false when there was nothing to play or it could
  /// not be played.
  Future<bool> play(String url);

  Future<void> stop();

  Future<void> dispose();
}

class JustAudioNature implements NatureAudio {
  final AudioPlayer _player;

  JustAudioNature({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  @override
  bool get playing => _player.playing;

  @override
  Future<bool> play(String url) async {
    if (url.isEmpty) return false;
    try {
      await _player.stop();
      await _player.setUrl(url);
      await _player.play();
      return true;
    } catch (error, stack) {
      AppLogger.error('nature audio failed', error: error, stackTrace: stack);
      return false;
    }
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
