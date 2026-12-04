import 'package:arunika_app/features/report/ui/play_time_scope.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:flutter/material.dart';

/// Shows a live viewfinder and reports the photo's path. Injected so widget
/// tests run without a camera.
typedef BhViewfinder = Widget Function(void Function(String path) onPhoto);

/// What every Berburu Huruf screen needs, passed down from the hub.
class BhSession {
  final BhRepository repository;
  final BhRecognizer recognizer;
  final HurufAudio audio;
  final BhViewfinder viewfinder;
  final Future<void> Function(BuildContext context) openPaywall;
  final String childId;
  final String childName;
  final BhPack pack;
  BhQuota quota;
  int level;
  bool english;

  /// English words are a premium feature the parent can switch off.
  bool get bilingual => quota.premium && english;

  BhSession({
    required this.repository,
    required this.recognizer,
    required this.audio,
    required this.viewfinder,
    required this.openPaywall,
    required this.childId,
    required this.childName,
    required this.pack,
    required this.quota,
    this.level = 1,
    this.english = true,
  });
}

Route<T> bhRoute<T>(String name, Widget screen) => MaterialPageRoute<T>(
  settings: RouteSettings(name: name),
  builder: (_) => PlayTimeScope(feature: 'berburu_huruf', child: screen),
);
