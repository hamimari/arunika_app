/// One library component as a pack manifest describes it (design D-PACK).
class ComponentMeta {
  final String id;
  final String name;
  final String grp;
  final String appTab;

  /// `dalam`, `luar` or `keduanya`.
  final String layer;
  final int w;
  final int h;
  final bool isPath;
  final bool unsafe;
  final bool blocking;
  final bool rotatable;
  final bool connects;
  final bool linksLayer;
  final bool visible;
  final int sort;

  /// Zip entry name and hash of the artwork; null in validator-only metadata.
  final String? svg;
  final String? sha256;

  const ComponentMeta({
    required this.id,
    this.name = '',
    this.grp = '',
    this.appTab = '',
    this.layer = 'keduanya',
    this.w = 1,
    this.h = 1,
    this.isPath = false,
    this.unsafe = false,
    this.blocking = false,
    this.rotatable = false,
    this.connects = false,
    this.linksLayer = false,
    this.visible = true,
    this.sort = 0,
    this.svg,
    this.sha256,
  });

  factory ComponentMeta.fromJson(Map<String, dynamic> j, {String? id}) =>
      ComponentMeta(
        id: id ?? j['id'] as String,
        name: j['name'] as String? ?? '',
        grp: j['grp'] as String? ?? '',
        appTab: j['app_tab'] as String? ?? '',
        layer: j['layer'] as String? ?? 'keduanya',
        w: (j['w'] as num?)?.toInt() ?? 1,
        h: (j['h'] as num?)?.toInt() ?? 1,
        isPath: j['is_path'] == true,
        unsafe: j['unsafe'] == true,
        blocking: j['blocking'] == true,
        rotatable: j['rotatable'] == true,
        connects: j['connects'] == true,
        linksLayer: j['links_layer'] == true,
        visible: j['visible'] != false,
        sort: (j['sort'] as num?)?.toInt() ?? 0,
        svg: j['svg'] as String?,
        sha256: j['sha256'] as String?,
      );

  bool allowedOn(String layerId) => layer == 'keduanya' || layer == layerId;

  /// Name for sentences ("Dekat kompor"), falling back to the id.
  String get label => name.isEmpty ? id.replaceAll('_', ' ') : name;
}

/// Component id to metadata.
typedef PackMeta = Map<String, ComponentMeta>;
