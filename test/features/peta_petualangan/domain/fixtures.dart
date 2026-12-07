import 'dart:convert';
import 'dart:io';

import 'package:arunika_app/features/peta_petualangan/domain/clue_filter.dart';
import 'package:arunika_app/features/peta_petualangan/domain/component.dart';

List<Map<String, dynamic>> fixtures(String name) => [
  for (final c
      in jsonDecode(
            File('test/fixtures/pp/${name}_fixtures.json').readAsStringSync(),
          )
          as List)
    (c as Map).cast<String, dynamic>(),
];

PackMeta packOf(Object? raw) => {
  for (final e in (raw as Map).entries)
    e.key as String: ComponentMeta.fromJson(
      (e.value as Map).cast<String, dynamic>(),
      id: e.key as String,
    ),
};

ClueFilter bundledFilter() => ClueFilter.fromJson(
  File(ClueFilter.assetPath).readAsStringSync(),
);
