import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/pp_pack.dart';
import '../domain/svg_allow_list.dart';

typedef PictureLoader = Future<PictureInfo> Function(Uint8List bytes);

Future<PictureInfo> _load(Uint8List bytes) =>
    vg.loadPicture(SvgBytesLoader(bytes), null);

/// One parsed picture per component of a pack. Artwork is checked against the
/// allow-list again before `flutter_svg` sees it; a failing or missing file
/// leaves no picture, and the painter draws a grey tile.
class SvgCache extends ChangeNotifier {
  final PpPack pack;
  final PictureLoader loader;
  final _pictures = <String, PictureInfo?>{};
  final _loading = <String, Future<void>>{};
  bool _disposed = false;

  SvgCache(this.pack, {PictureLoader? loader}) : loader = loader ?? _load;

  PictureInfo? picture(String id) => _pictures[id];

  bool isLoaded(String id) => _pictures.containsKey(id);

  Future<void> load(Iterable<String> ids) =>
      Future.wait([for (final id in ids.toSet()) _one(id)]);

  Future<void> _one(String id) {
    if (_pictures.containsKey(id)) return Future.value();
    return _loading[id] ??= _parse(id);
  }

  Future<void> _parse(String id) async {
    PictureInfo? info;
    try {
      final bytes = pack.svg(id);
      final max = pack.baseKinds.containsKey(id)
          ? SvgAllowList.baseMaxBytes
          : SvgAllowList.componentMaxBytes;
      if (bytes != null &&
          SvgAllowList.check(bytes, maxBytes: max) == null) {
        info = await loader(bytes);
      }
    } catch (e) {
      info = null;
    }
    if (_disposed) {
      info?.picture.dispose();
      return;
    }
    _pictures[id] = info;
    _loading.remove(id);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final info in _pictures.values) {
      info?.picture.dispose();
    }
    _pictures.clear();
    super.dispose();
  }
}
