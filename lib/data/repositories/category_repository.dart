import 'dart:convert';

import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/data/api/category_api.dart';
import 'package:arunika_app/data/models/response/category_item.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keys of the Belajar hub cards in the Belajar menu (`GET /categories`).
class BelajarMenuKey {
  static const String kartuAr = 'kartu_ar';
  static const String dongeng = 'dongeng';
  static const String angka = 'angka';
  static const String huruf = 'huruf';
  static const String tanyaAlam = 'tanya_alam';
}

/// The Belajar menu set in the backoffice: each Belajar hub card's name,
/// subtitle and icon image, by key. Turning a card on or off is a feature flag, not this.
///
/// Starts from the last menu cached on device, then refreshes from the
/// backend. A card with no row (never fetched, fetch failed with no cache,
/// or unknown key) keeps its built-in title, subtitle and icon.
class CategoryRepository extends ChangeNotifier {
  static const _cacheKey = 'belajar_menu';

  final CategoryApi api;
  Map<String, CategoryItem> _byKey = const {};
  Future<void>? _inFlight;
  bool _cacheLoaded = false;

  CategoryRepository(this.api);

  /// The name set for [key], or null to use the built-in title.
  String? nameFor(String key) {
    final name = _byKey[key]?.name.trim() ?? '';
    return name.isEmpty ? null : name;
  }

  /// The subtitle set for [key], or null to use the built-in one.
  String? descriptionFor(String key) {
    final text = _byKey[key]?.description.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// The image URL set for [key], or null to use the built-in icon.
  String? imageFor(String key) {
    final url = _byKey[key]?.imageUrl.trim() ?? '';
    return url.isEmpty ? null : url;
  }

  /// Loads the cached menu once, then fetches the latest. Concurrent calls
  /// share one request; failures keep the current menu.
  Future<void> refresh() =>
      _inFlight ??= _refresh().whenComplete(() => _inFlight = null);

  Future<void> _refresh() async {
    if (!_cacheLoaded) {
      _cacheLoaded = true;
      await _loadCached();
    }
    try {
      final items = CategoryItem.fromJsonList(await api.getCategories());
      _set(items);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode([for (final i in items) i.toJson()]),
      );
    } catch (e) {
      AppLogger.warning(
        'Failed to refresh the Belajar menu',
        name: 'BelajarMenu',
        error: e,
      );
    }
  }

  Future<void> _loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return;
      _set(CategoryItem.fromJsonList(jsonDecode(raw) as List<dynamic>));
    } catch (e) {
      AppLogger.warning(
        'Failed to read the cached Belajar menu',
        name: 'BelajarMenu',
        error: e,
      );
    }
  }

  void _set(List<CategoryItem> items) {
    final next = {
      for (final i in items)
        if (i.key.isNotEmpty) i.key: i,
    };
    final same =
        next.length == _byKey.length &&
        next.entries.every((e) {
          final old = _byKey[e.key];
          return old != null &&
              old.name == e.value.name &&
              old.description == e.value.description &&
              old.imageUrl == e.value.imageUrl;
        });
    if (same) return;
    _byKey = Map.unmodifiable(next);
    notifyListeners();
  }
}
