import 'dart:convert';

import 'package:flutter/services.dart';

/// Dart port of `petualangan.Filter` (design D-FILTER). The word lists are the
/// same bytes the backend embeds.
class ClueFilter {
  static const assetPath = 'assets/pp/clue_filter_words.json';

  static const reasonAddress = 'ADDRESS';
  static const reasonPhone = 'PHONE';
  static const reasonRude = 'RUDE';
  static const reasonUnsafePlace = 'UNSAFE_PLACE';

  final List<RegExp> _unsafe;
  final List<RegExp> _rude;

  ClueFilter({required List<String> unsafePlaces, required List<String> rude})
    : _unsafe = [
        for (final w in unsafePlaces)
          if (normalise(w).isNotEmpty)
            RegExp('(^| )${RegExp.escape(normalise(w))}(nya|mu|ku)?( |\$)'),
      ],
      _rude = [
        for (final w in rude)
          if (_collapse(normalise(w)).isNotEmpty)
            RegExp('(^| )${RegExp.escape(_collapse(normalise(w)))}( |\$)'),
      ];

  factory ClueFilter.fromJson(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return ClueFilter(
      unsafePlaces: (j['unsafe_places'] as List).cast<String>(),
      rude: (j['rude'] as List).cast<String>(),
    );
  }

  static Future<ClueFilter> load([AssetBundle? bundle]) async =>
      ClueFilter.fromJson(await (bundle ?? rootBundle).loadString(assetPath));

  /// Lowercase, everything outside `[a-z0-9]` becomes a space, runs collapsed.
  static String normalise(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  /// Sorted unique reasons found in [text].
  List<String> check(String text) {
    final n = normalise(text);
    return [
      if (_address(n)) reasonAddress,
      if (_phone(text, n)) reasonPhone,
      if (_isRude(text)) reasonRude,
      if (_unsafe.any((r) => r.hasMatch(n))) reasonUnsafePlace,
    ];
  }

  static final _mobile = RegExp(r'(^|[^0-9])(\+?62|0)8[0-9]{7,12}([^0-9]|$)');
  static final _digitRun = RegExp(r'[0-9]{7,}');
  static const _phoneWords = {
    'wa',
    'whatsapp',
    'telp',
    'telepon',
    'hp',
    'nomor',
  };
  static final _fourDigits = RegExp(r'^[0-9]{4,}$');

  static bool _phone(String original, String n) {
    final squeezed = original.replaceAll(RegExp(r'[ \-.()/]'), '');
    if (_mobile.hasMatch(squeezed) || _digitRun.hasMatch(squeezed)) return true;
    final words = n.split(' ');
    for (var i = 0; i < words.length; i++) {
      if (!_phoneWords.contains(words[i])) continue;
      for (var k = i + 1; k <= i + 2 && k < words.length; k++) {
        if (_fourDigits.hasMatch(words[k])) return true;
      }
    }
    return false;
  }

  static final _street = RegExp(
    r'(^| )(jl|jln|jalan|gg|gang|blok|no|nomor|rt|rw|kav|kavling|komplek|kompleks|perum|perumahan)( [a-z]+){0,3} [0-9]{1,4}( |$)',
  );
  static final _postcode = RegExp(r'(^| )[1-9][0-9]{4}( |$)');

  static bool _address(String n) => _street.hasMatch(n) || _postcode.hasMatch(n);

  /// Collapses every run of the same letter to one letter.
  static String _collapse(String s) =>
      s.replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);

  bool _isRude(String original) {
    const digits = {'0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't'};
    final lowered = original
        .toLowerCase()
        .replaceAll('@', 'a')
        .replaceAll(r'$', 's');
    final mapped = normalise(lowered)
        .replaceAllMapped(RegExp('[0-9]'), (m) => digits[m[0]] ?? ' ')
        .trim();
    final words = <String>[];
    final single = <String>[];
    void flush() {
      if (single.length >= 3) {
        words.add(single.join());
      } else {
        words.addAll(single);
      }
      single.clear();
    }

    for (final w in mapped.split(RegExp(' +'))) {
      if (w.length == 1) {
        single.add(w);
      } else {
        flush();
        words.add(w);
      }
    }
    flush();
    final r = _collapse(words.join(' '));
    return _rude.any((p) => p.hasMatch(r));
  }
}
