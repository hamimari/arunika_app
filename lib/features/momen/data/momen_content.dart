import 'dart:convert';
import 'dart:ui' show Color;

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_defaults.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MomenIdea {
  final int minMonths;
  final int maxMonths;
  final String text;
  final String? milestoneLabel;
  final MomentTag tag;
  const MomenIdea(
    this.minMonths,
    this.maxMonths,
    this.text,
    this.milestoneLabel,
    this.tag,
  );

  factory MomenIdea.fromJson(Map<String, dynamic> j) => MomenIdea(
    j['min_months'] as int? ?? 0,
    j['max_months'] as int? ?? 96,
    j['text'] as String? ?? '',
    j['milestone_label'] as String?,
    MomentTag.values.where((t) => t.name == j['tag']).firstOrNull ??
        MomentTag.bebas,
  );

  bool fits(int months, {int slack = 0}) =>
      months >= minMonths - slack && months <= maxMonths + slack;
}

class MomenEventDef {
  final String key;
  final String name;
  final String whenLabel;
  final String note;
  final String? illustrationUrl;

  /// Month of age where the Peta map puts the flag; null: not on the map.
  final int? month;
  const MomenEventDef(
    this.key,
    this.name,
    this.whenLabel,
    this.note,
    this.illustrationUrl, {
    this.month,
  });

  factory MomenEventDef.fromJson(Map<String, dynamic> j) => MomenEventDef(
    j['key'] as String? ?? '',
    j['name'] as String? ?? '',
    j['when_label'] as String? ?? '',
    j['note'] as String? ?? '',
    j['illustration_url'] as String?,
    month: j['month'] as int?,
  );
}

class MomenTheme {
  final String key;
  final String name;
  final Color bg;
  final Color ink;
  final Color accent;
  final String stickerSet;
  final bool premium;
  const MomenTheme(
    this.key,
    this.name,
    this.bg,
    this.ink,
    this.accent,
    this.stickerSet,
    this.premium,
  );

  static Color _c(Object? v, Color fallback) {
    final s = (v as String? ?? '').replaceFirst('#', '');
    final n = int.tryParse(s, radix: 16);
    return n == null || s.length != 6 ? fallback : Color(0xFF000000 | n);
  }

  factory MomenTheme.fromJson(Map<String, dynamic> j) => MomenTheme(
    j['key'] as String? ?? '',
    j['name'] as String? ?? '',
    _c(j['bg'], const Color(0xFFFFF8F1)),
    _c(j['ink'], const Color(0xFF231F1C)),
    _c(j['accent'], const Color(0xFFC8581A)),
    j['sticker_set'] as String? ?? 'polos',
    j['tier'] == 'premium',
  );
}

/// Colours and artwork of the Peta map for one year of age.
class MomenMapTheme {
  final int year;
  final String name;
  final String landmarkLabel;
  final Color sky;
  final Color path;
  final Color pathEdge;
  final Color pathDone;

  /// Text of the year badge and the landmark label, and their background.
  final Color ink;
  final Color chip;

  /// Where the landmark label sits on the 390 × 1640 grid.
  final double labelY;
  final String sceneryUrl;
  final String cloudUrl;
  final String butterflyUrl;
  final String balloonsUrl;
  final String landmarkUrl;

  const MomenMapTheme({
    required this.year,
    required this.name,
    required this.landmarkLabel,
    required this.sky,
    required this.path,
    required this.pathEdge,
    required this.pathDone,
    this.ink = const Color(0xFF3F7A1F),
    this.chip = const Color(0xFFFFFFFF),
    this.labelY = 262,
    required this.sceneryUrl,
    required this.cloudUrl,
    required this.butterflyUrl,
    required this.balloonsUrl,
    required this.landmarkUrl,
  });

  factory MomenMapTheme.fromJson(Map<String, dynamic> j) => MomenMapTheme(
    year: j['year'] as int? ?? 1,
    name: j['name'] as String? ?? '',
    landmarkLabel: j['landmark_label'] as String? ?? '',
    sky: MomenTheme._c(j['sky'], const Color(0xFFCFEAF7)),
    path: MomenTheme._c(j['path'], const Color(0xFFF6E6C8)),
    pathEdge: MomenTheme._c(j['path_edge'], const Color(0xFFE9D3AE)),
    pathDone: MomenTheme._c(j['path_done'], const Color(0xFFF3C99A)),
    ink: MomenTheme._c(j['ink'], const Color(0xFF3F7A1F)),
    chip: MomenTheme._c(j['chip'], const Color(0xFFFFFFFF)),
    labelY: (j['label_y'] as num?)?.toDouble() ?? 262,
    sceneryUrl: j['scenery_url'] as String? ?? '',
    cloudUrl: j['cloud_url'] as String? ?? '',
    butterflyUrl: j['butterfly_url'] as String? ?? '',
    balloonsUrl: j['balloons_url'] as String? ?? '',
    landmarkUrl: j['landmark_url'] as String? ?? '',
  );
}

class MomenContent {
  final List<MomenIdea> ideas;
  final List<MomenEventDef> events;
  final List<MomenTheme> themes;
  final List<MomenMapTheme> mapThemes;
  final String? etag;
  const MomenContent(
    this.ideas,
    this.events,
    this.themes,
    this.etag, {
    this.mapThemes = const [],
  });

  factory MomenContent.fromJson(Map<String, dynamic> j) => MomenContent(
    [
      for (final e in (j['ideas'] as List? ?? const []))
        MomenIdea.fromJson((e as Map).cast()),
    ],
    [
      for (final e in (j['events'] as List? ?? const []))
        MomenEventDef.fromJson((e as Map).cast()),
    ],
    [
      for (final e in (j['themes'] as List? ?? const []))
        MomenTheme.fromJson((e as Map).cast()),
    ],
    j['etag'] as String?,
    mapThemes: [
      for (final e in (j['map_themes'] as List? ?? const []))
        MomenMapTheme.fromJson((e as Map).cast()),
    ],
  );

  /// The theme of [year], else of the nearest earlier year, else the bundled one.
  MomenMapTheme mapTheme(int year) {
    final all = mapThemes.isNotEmpty
        ? mapThemes
        : [
            for (final e in momenDefaultContent['map_themes'] as List)
              MomenMapTheme.fromJson((e as Map).cast()),
          ];
    final earlier = all.where((t) => t.year <= year).toList()
      ..sort((a, b) => b.year.compareTo(a.year));
    return earlier.firstOrNull ?? all.first;
  }

  /// Up to [limit] ideas for a child of [months] months.
  List<MomenIdea> ideasFor(int months, {int limit = 4}) =>
      ideas.where((i) => i.fits(months)).take(limit).toList();

  /// Ideas with a milestone label within two months of [months].
  List<MomenIdea> milestonesFor(int months) => ideas
      .where((i) => i.milestoneLabel != null && i.fits(months, slack: 2))
      .toList();

  MomenTheme theme(String key) =>
      themes.firstWhere((t) => t.key == key, orElse: () => themes.first);

  /// "5 bulan" style label used by the idea heading.
  static String ageHeading(DateTime birth, DateTime today) =>
      MomenAge.of(birth, today).cardLabel;
}

/// Content from the backoffice, cached with its ETag (design D11).
class MomenContentRepository {
  static const cacheKey = 'momen_content_v1';

  final MomenApi api;
  MomenContent? _current;

  MomenContentRepository(this.api);

  MomenContent get current =>
      _current ?? MomenContent.fromJson(momenDefaultContent);

  Future<MomenContent> load() async {
    if (_current != null) return _current!;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(cacheKey);
    if (raw != null) {
      try {
        _current = MomenContent.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    return current;
  }

  /// Fetches with `If-None-Match`; keeps the cache when nothing changed or
  /// the call fails.
  Future<MomenContent> refresh() async {
    final cached = await load();
    try {
      final fresh = await api.content(etag: cached.etag);
      if (fresh != null && (fresh['themes'] as List? ?? const []).isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(cacheKey, jsonEncode(fresh));
        _current = MomenContent.fromJson(fresh);
      }
    } catch (e) {
      AppLogger.warning(
        'Momen content refresh failed',
        name: 'Momen',
        error: e,
      );
    }
    return current;
  }
}
