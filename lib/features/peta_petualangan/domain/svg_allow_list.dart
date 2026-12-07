import 'dart:convert';

import 'package:xml/xml_events.dart';

/// Dart port of `petualangan.CheckSVG` (design D-PACK): rejects, never
/// rewrites. Run before any artwork is handed to `flutter_svg`.
class SvgAllowList {
  static const componentMaxBytes = 40960;
  static const baseMaxBytes = 81920;
  static const maxElements = 2000;
  static const maxDepth = 20;
  static const maxUses = 50;

  static const elements = {
    'svg',
    'g',
    'defs',
    'title',
    'desc',
    'path',
    'rect',
    'circle',
    'ellipse',
    'line',
    'polyline',
    'polygon',
    'linearGradient',
    'radialGradient',
    'stop',
    'clipPath',
    'use',
  };

  static const _presentation = {
    'fill',
    'fill-opacity',
    'fill-rule',
    'stroke',
    'stroke-width',
    'stroke-opacity',
    'stroke-linecap',
    'stroke-linejoin',
    'stroke-miterlimit',
    'stroke-dasharray',
    'opacity',
    'stop-color',
    'stop-opacity',
    'clip-path',
  };

  static const attributes = {
    ..._presentation,
    'id',
    'class',
    'd',
    'x',
    'y',
    'x1',
    'y1',
    'x2',
    'y2',
    'cx',
    'cy',
    'r',
    'rx',
    'ry',
    'width',
    'height',
    'points',
    'viewBox',
    'preserveAspectRatio',
    'transform',
    'offset',
    'gradientUnits',
    'gradientTransform',
    'spreadMethod',
    'fx',
    'fy',
    'clipPathUnits',
    'href',
    'xmlns',
    'version',
    'style',
  };

  static const _svgNs = 'http://www.w3.org/2000/svg';
  static const _xlinkNs = 'http://www.w3.org/1999/xlink';
  static final _fragment = RegExp(r'^#[A-Za-z_][A-Za-z0-9_\-]*$');
  static final _urlRef = RegExp(r'^url\(#[A-Za-z_][A-Za-z0-9_\-]*\)$');
  static final _number = RegExp(
    r'^[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][+-]?[0-9]+)?$',
  );
  // Only the predefined and numeric references exist without a DTD.
  static final _unknownEntity = RegExp(
    r'&(?!(amp|lt|gt|quot|apos|#[0-9]+|#x[0-9a-fA-F]+);)',
  );

  /// Null when the file is allowed, else the reason it is refused.
  static String? check(List<int> bytes, {int maxBytes = componentMaxBytes}) {
    if (bytes.length > maxBytes) return 'too_large';
    var text = '';
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      return 'not_svg';
    }
    if (bytes.contains(0)) return 'not_svg';
    if (text.startsWith('﻿')) text = text.substring(1);
    // Refused on the raw text, so no parser ever expands an entity.
    final upper = text.toUpperCase();
    if (upper.contains('<!DOCTYPE')) return 'doctype';
    if (upper.contains('<!ENTITY')) return 'entity';
    if (upper.contains('<![CDATA[')) return 'cdata';

    var count = 0;
    var roots = 0;
    var first = true;
    // Namespace declarations in scope, one entry per open element.
    final scopes = <Map<String, String>>[];
    final uses = _UseGraph();
    try {
      for (final event in parseEvents(
        text,
        validateNesting: true,
        validateDocument: false,
      )) {
        final isFirst = first;
        first = false;
        if (event is XmlDeclarationEvent) {
          if (!isFirst) return 'processing_instruction';
        } else if (event is XmlProcessingEvent) {
          return 'processing_instruction';
        } else if (event is XmlDoctypeEvent) {
          return 'doctype';
        } else if (event is XmlTextEvent) {
          if (scopes.isEmpty && event.value.trim().isNotEmpty) {
            return 'malformed';
          }
        } else if (event is XmlStartElementEvent) {
          count++;
          final depth = scopes.length + 1;
          final scope = <String, String>{...?scopes.lastOrNull};
          for (final a in event.attributes) {
            if (a.name == 'xmlns') scope[''] = a.value;
            if (a.name.startsWith('xmlns:')) {
              scope[a.name.substring(6)] = a.value;
            }
          }
          final colon = event.name.indexOf(':');
          final prefix = colon < 0 ? '' : event.name.substring(0, colon);
          final local = event.name.substring(colon + 1);
          final ns = scope[prefix];
          if (depth == 1) {
            roots++;
            if (roots > 1 || local != 'svg' || ns != _svgNs) return 'not_svg';
          }
          if (ns != _svgNs || !elements.contains(local)) {
            return 'element:$local';
          }
          if (count > maxElements) return 'too_many_elements';
          if (depth > maxDepth) return 'too_deep';
          final reason = _checkAttributes(event, scope);
          if (reason != null) return reason;
          if (depth == 1 && !_hasViewBox(event)) return 'no_viewbox';
          uses.open(event, local);
          if (uses.count > maxUses) return 'too_many_uses';
          if (event.isSelfClosing) {
            uses.close();
          } else {
            scopes.add(scope);
          }
        } else if (event is XmlEndElementEvent) {
          scopes.removeLast();
          uses.close();
        }
      }
    } catch (_) {
      return 'malformed';
    }
    if (_unknownEntity.hasMatch(
      text.replaceAll(RegExp('<!--.*?-->', dotAll: true), ''),
    )) {
      return 'malformed';
    }
    if (roots != 1 || scopes.isNotEmpty) return 'not_svg';
    return uses.nested ? 'use_nested' : null;
  }

  static String? _checkAttributes(
    XmlStartElementEvent element,
    Map<String, String> scope,
  ) {
    final seen = <String>{};
    for (final a in element.attributes) {
      var name = a.name;
      if (!seen.add(name)) return 'attr:$name';
      if (name == 'xmlns') {
        if (a.value != _svgNs) return 'attr:$name';
        continue;
      }
      if (name == 'xmlns:xlink') {
        if (a.value != _xlinkNs) return 'attr:$name';
        continue;
      }
      final colon = name.indexOf(':');
      if (colon >= 0 && scope[name.substring(0, colon)] == _xlinkNs) {
        name = 'xlink:${name.substring(colon + 1)}';
      }
      if (name == 'href' || name == 'xlink:href') {
        if (!_fragment.hasMatch(a.value)) return 'href';
        continue;
      }
      if (!attributes.contains(name)) return 'attr:$name';
      if (name == 'style') {
        if (!_safeStyle(a.value)) return 'style';
        continue;
      }
      // A backslash is a CSS escape, which could spell url( unseen.
      if (a.value.contains(r'\')) return 'attr:$name';
      if (a.value.toLowerCase().contains('url(') &&
          !_urlRef.hasMatch(a.value)) {
        return 'url';
      }
    }
    return null;
  }

  static bool _safeStyle(String style) {
    for (var declaration in style.split(';')) {
      declaration = declaration.trim();
      if (declaration.isEmpty) continue;
      final at = declaration.indexOf(':');
      if (at < 0 ||
          !_presentation.contains(declaration.substring(0, at).trim())) {
        return false;
      }
      final value = declaration.substring(at + 1).trim();
      final lower = value.toLowerCase();
      for (final bad in const ['expression', '@', r'\', '/*']) {
        if (lower.contains(bad)) return false;
      }
      if (lower.contains('url(') && !_urlRef.hasMatch(value)) return false;
    }
    return true;
  }

  static bool _hasViewBox(XmlStartElementEvent root) {
    for (final a in root.attributes) {
      if (a.name != 'viewBox') continue;
      final parts = a.value
          .split(RegExp(r'[ ,\t\n\r]+'))
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length != 4 || !parts.every(_number.hasMatch)) return false;
      return double.parse(parts[2]) > 0 && double.parse(parts[3]) > 0;
    }
    return false;
  }
}

/// Finds `<use>` chains. A use of something that holds another use multiplies
/// at every level, so a few hundred bytes could draw billions of shapes on a
/// child's phone (or loop for ever).
class _UseGraph {
  int count = 0;
  final _open = <String>[];
  final _holds = <String>{};
  final _targets = <String>[];

  void open(XmlStartElementEvent element, String local) {
    var id = '';
    var target = '';
    for (final a in element.attributes) {
      if (a.name == 'id') id = a.value;
      if (a.name == 'href' || a.name.endsWith(':href')) {
        target = a.value.startsWith('#') ? a.value.substring(1) : a.value;
      }
    }
    _open.add(id);
    if (local != 'use') return;
    count++;
    _targets.add(target);
    _holds.addAll(_open.where((holder) => holder.isNotEmpty));
  }

  void close() => _open.removeLast();

  bool get nested => _targets.any(_holds.contains);
}
