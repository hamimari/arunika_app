import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:just_audio/just_audio.dart';

/// Plays the recorded lines of an answer.
///
/// It is an interface so the screens can be tested without an audio device,
/// and because what matters is testable: the warning is played first and
/// alone, and a line with no recording is not played at all. The backend
/// leaves the URL out when a recording no longer matches its words, and
/// reading the wrong words aloud would be worse than silence.
abstract class NatureAudio {
  factory NatureAudio() = JustAudioNature;

  bool get playing;

  /// Plays one line. Returns false when there was nothing to play or it could
  /// not be played.
  Future<bool> play(String url);

  /// Fetches a recording without playing it, so the warning starts without a
  /// pause when the answer appears.
  Future<void> prefetch(String url);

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
  Future<void> prefetch(String url) async {
    if (url.isEmpty) return;
    try {
      await _player.setUrl(url);
    } catch (_) {
      // A recording that cannot be fetched is simply not played.
    }
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
