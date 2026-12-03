import 'dart:async';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/media/media_cache.dart';
import 'package:just_audio/just_audio.dart';

/// The chime played when a pop-up opens. One fixed file for the whole
/// app, so it is a constant rather than content from the backend. Files are
/// cached on the device (see [MediaCache]); to change the sound, upload it
/// under a new filename and update this URL.
const feedbackSuccessSoundUrl =
    'https://media.haloarunika.com/sounds/correct_1_marimba_lompat.mp3';

/// The boing played when a "not yet" pop-up opens. Same rules as above.
const feedbackRetrySoundUrl =
    'https://media.haloarunika.com/sounds/failed_2_boing_lucu.mp3';

/// Plays the success chime. Replaceable so widget tests need no platform
/// audio player.
class FeedbackSound {
  FeedbackSound._();

  /// Called when a success pop-up opens. Tests set this to a no-op or spy.
  static void Function() playSuccess = _playSuccess;

  /// Called when a "not yet" pop-up opens. Tests set this to a no-op or spy.
  static void Function() playRetry = _playRetry;

  static AudioPlayer? _player;

  static void _playSuccess() => unawaited(_play(feedbackSuccessSoundUrl));

  static void _playRetry() => unawaited(_play(feedbackRetrySoundUrl));

  static Future<void> _play(String url) async {
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await MediaCache.setAudioUrl(player, url);
      // play() completes when playback ends; don't wait for it.
      unawaited(player.play());
    } catch (e) {
      // A missing sound must never get in the way of the pop-up.
      AppLogger.warning('Feedback sound failed', name: 'Feedback', error: e);
    }
  }
}
