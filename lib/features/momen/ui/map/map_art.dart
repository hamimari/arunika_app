import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Draws one map image at the given size.
typedef MapArtBuilder =
    Widget Function(String url, double width, double height);

const _bundledBase = 'https://media.haloarunika.com/momen/map/year-1/';

/// The year 1 art ships in the app so the first map needs no network. Other
/// images are downloaded once; until then the year 1 piece stands in.
Widget mapArt(String url, double width, double height) =>
    _MapArt(url: url, width: width, height: height);

class _MapArt extends StatefulWidget {
  final String url;
  final double width;
  final double height;
  const _MapArt({required this.url, required this.width, required this.height});

  @override
  State<_MapArt> createState() => _MapArtState();
}

class _MapArtState extends State<_MapArt> {
  Future<File>? _file;

  String get _name =>
      Uri.tryParse(widget.url)?.pathSegments.lastOrNull ?? 'scenery.svg';

  void _load() =>
      _file = widget.url.isEmpty || widget.url.startsWith(_bundledBase)
      ? null
      : DefaultCacheManager().getSingleFile(widget.url);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_MapArt old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _load();
  }

  Widget _bundled() => SvgPicture.asset(
    'assets/momen/map/year-1/$_name',
    width: widget.width,
    height: widget.height,
    fit: BoxFit.fill,
  );

  @override
  Widget build(BuildContext context) => _file == null
      ? _bundled()
      : FutureBuilder<File>(
          future: _file,
          builder: (_, s) => s.data == null
              ? _bundled()
              : SvgPicture.file(
                  s.data!,
                  width: widget.width,
                  height: widget.height,
                  fit: BoxFit.fill,
                ),
        );
}
