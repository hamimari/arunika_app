// Builds assets/pp/pack_bundled.zip (component pack version 0) from
// assets/pp/placeholder/*.svg. Run from the repo root:
//   dart run scripts/build_pp_placeholder_pack.dart
// The component list and templates repeat the backend seeds (migration V79);
// the first pack published there replaces this one on every phone.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

const _source = 'assets/pp/placeholder';
const _target = 'assets/pp/pack_bundled.zip';

/// id, name, group, tab, layer, w, h, flags.
/// u unsafe, b blocking, r rotatable, p path, c connects, l links a layer.
const _components = [
  ['kupu', 'Kupu-kupu', 'hiasan', 'stiker', 'keduanya', 1, 1, 'r'],
  ['bunga', 'Bunga', 'hiasan', 'stiker', 'keduanya', 1, 1, ''],
  ['batu', 'Batu', 'hiasan', 'stiker', 'keduanya', 1, 1, ''],
  ['pohon', 'Pohon', 'alam', 'gambar', 'luar', 1, 1, ''],
  ['cemara', 'Cemara', 'alam', 'gambar', 'luar', 1, 1, ''],
  ['semak', 'Semak', 'alam', 'gambar', 'luar', 1, 1, ''],
  ['kolam', 'Kolam', 'alam', 'gambar', 'luar', 2, 1, 'u'],
  ['rumah', 'Rumah', 'bangunan', 'gambar', 'luar', 2, 2, 'l'],
  ['sekolah', 'Sekolah', 'bangunan', 'gambar', 'luar', 2, 2, 'l'],
  ['pagar', 'Pagar', 'bangunan', 'jalur', 'luar', 1, 1, 'pcr'],
  ['kotak_surat', 'Kotak surat', 'bangunan', 'gambar', 'luar', 1, 1, ''],
  ['ayunan', 'Ayunan', 'bermain', 'gambar', 'luar', 1, 1, 'r'],
  ['perosotan', 'Perosotan', 'bermain', 'gambar', 'luar', 1, 1, 'r'],
  ['bangku', 'Bangku', 'bermain', 'gambar', 'luar', 1, 1, 'r'],
  ['jalan_setapak', 'Jalan setapak', 'jalur', 'jalur', 'luar', 1, 1, 'pc'],
  ['jalan_raya', 'Jalan raya', 'jalur', 'jalur', 'luar', 1, 1, 'pcu'],
  ['kasur', 'Kasur', 'perabot', 'perabot', 'dalam', 1, 2, 'r'],
  ['sofa', 'Sofa', 'perabot', 'perabot', 'dalam', 2, 1, 'r'],
  ['lemari', 'Lemari', 'perabot', 'perabot', 'dalam', 2, 1, 'rb'],
  ['tv', 'Meja TV', 'perabot', 'perabot', 'dalam', 2, 1, 'r'],
  ['meja_makan', 'Meja makan', 'perabot', 'perabot', 'dalam', 2, 2, 'r'],
  ['meja_belajar', 'Meja belajar', 'perabot', 'perabot', 'dalam', 2, 1, 'r'],
  ['rak_buku', 'Rak buku', 'perabot', 'perabot', 'dalam', 2, 1, 'r'],
  ['karpet', 'Karpet', 'mainan', 'mainan', 'dalam', 3, 2, 'r'],
  ['kotak_mainan', 'Kotak mainan', 'mainan', 'mainan', 'dalam', 1, 1, ''],
  ['pot_tanaman', 'Tanaman', 'mainan', 'mainan', 'dalam', 1, 1, ''],
  ['kompor', 'Kompor', 'ruang', 'ruangan', 'dalam', 1, 1, 'ru'],
  ['bak_mandi', 'Bak mandi', 'ruang', 'ruangan', 'dalam', 2, 1, 'ru'],
  ['tangga', 'Tangga', 'ruang', 'ruangan', 'dalam', 1, 2, 'ru'],
  ['kulkas', 'Kulkas', 'ruang', 'ruangan', 'dalam', 1, 1, 'b'],
  ['bendera', 'Bendera', 'penanda', 'penanda', 'keduanya', 1, 1, ''],
  ['peti', 'Peti harta', 'penanda', 'penanda', 'keduanya', 1, 1, ''],
];

const _bases = [
  ['halaman_v2', 'outside'],
  ['denah_2kamar_v1', 'inside'],
  ['denah_sekolah_v1', 'inside'],
];

Map<String, Object> _item(
  String id,
  String c,
  int x,
  int y, {
  String? room,
  String? links,
}) => {
  'id': id,
  'c': c,
  'x': x,
  'y': y,
  'rot': 0,
  'by': 'parent',
  'room': ?room,
  'links': ?links,
};

Map<String, Object> _path(String id, String c, List<List<int>> pts) => {
  'id': id,
  'c': c,
  'pts': pts,
  'by': 'parent',
};

Map<String, Object> _room(
  String id,
  String name,
  String kind,
  List<int> rect,
) => {'id': id, 'name': name, 'kind': kind, 'rect': rect};

Map<String, Object> _layer(
  String id,
  String base, {
  List<Object> items = const [],
  List<Object> paths = const [],
  List<Object> rooms = const [],
}) => {
  'id': id,
  'kind': id == 'dalam' ? 'inside' : 'outside',
  'base': base,
  'items': items,
  'paths': paths,
  'labels': <Object>[],
  'rooms': rooms,
  'strokes': <Object>[],
};

Map<String, Object> _door(List<int> inside, List<int> outside) => {
  'id': 'door_front',
  'a': {'layer': 'dalam', 'x': inside[0], 'y': inside[1]},
  'b': {'layer': 'luar', 'x': outside[0], 'y': outside[1]},
};

Map<String, Object> _template(
  String id,
  String name,
  List<Map<String, Object>> layers, {
  List<Object> doors = const [],
  bool premium = false,
}) => {
  'id': id,
  'name': name,
  'layers': [for (final l in layers) l['id']!],
  'premium': premium,
  'doc': {
    'schema': 1,
    'name': name,
    'template': id,
    'pack': {'id': 'komponen', 'version': 0},
    'grid': {'cols': 14, 'rows': 18, 'cell': 25},
    'layers': layers,
    'doors': doors,
  },
};

final _templates = [
  _template(
    'rumah_halaman',
    'Rumah + halaman',
    [
      _layer(
        'dalam',
        'denah_2kamar_v1',
        rooms: [
          _room('r1', 'Kamar', 'kamar', [0, 0, 6, 7]),
          _room('r2', 'Kamar mandi', 'kamar_mandi', [6, 0, 4, 4]),
          _room('r3', 'Dapur', 'dapur', [10, 0, 4, 7]),
          _room('r4', 'Ruang keluarga', 'ruang_keluarga', [0, 7, 14, 11]),
        ],
        items: [
          _item('i1', 'kasur', 1, 1, room: 'r1'),
          _item('i2', 'bak_mandi', 7, 1, room: 'r2'),
          _item('i3', 'kompor', 11, 1, room: 'r3'),
          _item('i4', 'sofa', 3, 10, room: 'r4'),
        ],
      ),
      _layer(
        'luar',
        'halaman_v2',
        items: [
          _item('i5', 'rumah', 3, 4, links: 'door_front'),
          _item('i6', 'kolam', 10, 3),
          _item('i7', 'perosotan', 9, 12),
          _item('i8', 'bunga', 6, 7),
        ],
        paths: [
          _path('p1', 'jalan_setapak', [
            [4, 6],
            [5, 11],
            [7, 16],
          ]),
          _path('p2', 'jalan_raya', [
            [0, 17],
            [13, 17],
          ]),
        ],
      ),
    ],
    doors: [
      _door([7, 16], [4, 6]),
    ],
  ),
  _template('dalam_rumah', 'Dalam rumah saja', [
    _layer(
      'dalam',
      'denah_2kamar_v1',
      rooms: [
        _room('r1', 'Kamar 1', 'kamar', [0, 0, 7, 7]),
        _room('r2', 'Kamar 2', 'kamar', [7, 0, 7, 7]),
        _room('r3', 'Kamar mandi', 'kamar_mandi', [0, 7, 4, 4]),
        _room('r4', 'Dapur', 'dapur', [10, 7, 4, 5]),
        _room('r5', 'Ruang keluarga', 'ruang_keluarga', [0, 11, 14, 7]),
      ],
      items: [
        _item('i1', 'kasur', 1, 1, room: 'r1'),
        _item('i2', 'kasur', 8, 1, room: 'r2'),
        _item('i3', 'sofa', 5, 13, room: 'r5'),
        _item('i4', 'kompor', 12, 8, room: 'r4'),
      ],
    ),
  ]),
  _template('halaman', 'Halaman atau taman', [
    _layer(
      'luar',
      'halaman_v2',
      items: [
        _item('i1', 'pohon', 2, 3),
        _item('i2', 'bangku', 9, 5),
        _item('i3', 'bunga', 4, 10),
        _item('i4', 'ayunan', 10, 12),
      ],
      paths: [
        _path('p1', 'jalan_setapak', [
          [7, 17],
          [6, 10],
          [8, 3],
        ]),
      ],
    ),
  ]),
  _template(
    'sekolah',
    'Sekolah',
    premium: true,
    [
      _layer(
        'dalam',
        'denah_sekolah_v1',
        rooms: [
          _room('r1', 'Kelas', 'kelas', [0, 0, 7, 7]),
          _room('r2', 'Perpustakaan', 'perpustakaan', [7, 0, 7, 7]),
          _room('r3', 'Toilet', 'toilet', [0, 7, 4, 5]),
          _room('r4', 'Kantin', 'kantin', [9, 7, 5, 6]),
        ],
      ),
      _layer(
        'luar',
        'halaman_v2',
        items: [
          _item('i1', 'sekolah', 3, 4, links: 'door_front'),
          _item('i2', 'ayunan', 9, 11),
          _item('i3', 'perosotan', 4, 13),
        ],
      ),
    ],
    doors: [
      _door([7, 16], [4, 6]),
    ],
  ),
];

(String, String) _art(String id, Map<String, Uint8List> files) {
  final bytes = File('$_source/$id.svg').readAsBytesSync();
  files['svg/$id.svg'] = bytes;
  return ('svg/$id.svg', sha256.convert(bytes).toString());
}

void main() {
  final files = <String, Uint8List>{};
  final components = <Object>[];
  for (final (i, c) in _components.indexed) {
    final id = c[0] as String, flags = c[7] as String;
    final (svg, hash) = _art(id, files);
    components.add({
      'id': id,
      'name': c[1],
      'grp': c[2],
      'app_tab': c[3],
      'layer': c[4],
      'w': c[5],
      'h': c[6],
      'is_path': flags.contains('p'),
      'unsafe': flags.contains('u'),
      'blocking': flags.contains('b'),
      'rotatable': flags.contains('r'),
      'connects': flags.contains('c'),
      'links_layer': flags.contains('l'),
      'visible': true,
      'sort': (i + 1) * 10,
      'svg': svg,
      'sha256': hash,
    });
  }
  final bases = <Object>[];
  for (final b in _bases) {
    final (svg, hash) = _art(b[0], files);
    bases.add({'id': b[0], 'kind': b[1], 'svg': svg, 'sha256': hash});
  }

  final archive = Archive();
  void add(String name, List<int> bytes) => archive.addFile(
    ArchiveFile.bytes(name, bytes)..lastModTime = 315532800,
  );
  add(
    'manifest.json',
    utf8.encode(
      jsonEncode({
        'pack': 'komponen',
        'version': 0,
        'published_at': '2026-01-01T00:00:00Z',
        'components': components,
        'bases': bases,
        'templates': _templates,
      }),
    ),
  );
  for (final e in files.entries) {
    add(e.key, e.value);
  }
  final zip = ZipEncoder().encodeBytes(
    archive,
    modified: DateTime.utc(2026),
  );
  File(_target).writeAsBytesSync(zip);
  stdout.writeln('$_target: ${zip.length} bytes, ${files.length} svg files');
}
