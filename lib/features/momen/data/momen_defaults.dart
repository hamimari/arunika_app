/// Content shown until the first `GET /momen/content` answers: the rows
/// seeded by the backend migration V78 (live ones only).
const momenDefaultContent = <String, dynamic>{
  'ideas': [
    {'id': 'i1', 'min_months': 0, 'max_months': 1, 'text': 'Foto pertama di rumah', 'milestone_label': null, 'tag': 'bebas'},
    {'id': 'i2', 'min_months': 2, 'max_months': 3, 'text': 'Senyum sosial pertama', 'milestone_label': 'Tersenyum saat diajak bicara', 'tag': 'milestone'},
    {'id': 'i3', 'min_months': 4, 'max_months': 6, 'text': 'Tengkurap pertama', 'milestone_label': 'Tengkurap sendiri', 'tag': 'milestone'},
    {'id': 'i4', 'min_months': 4, 'max_months': 6, 'text': 'Ketawa keras pertama', 'milestone_label': 'Tertawa keras', 'tag': 'milestone'},
    {'id': 'i5', 'min_months': 6, 'max_months': 6, 'text': 'Suapan MPASI pertama', 'milestone_label': null, 'tag': 'mpasi'},
    {'id': 'i6', 'min_months': 6, 'max_months': 9, 'text': 'Gigi pertama tumbuh', 'milestone_label': null, 'tag': 'bebas'},
    {'id': 'i7', 'min_months': 9, 'max_months': 12, 'text': 'Langkah pertama', 'milestone_label': 'Berjalan dengan bantuan', 'tag': 'milestone'},
    {'id': 'i8', 'min_months': 12, 'max_months': 18, 'text': 'Kata pertama', 'milestone_label': 'Mengucap 1–3 kata', 'tag': 'milestone'},
  ],
  'events': [
    {'id': 'e1', 'key': 'aqiqah', 'name': 'Aqiqah', 'when_label': 'hari ke-7', 'note': 'Umumnya keluarga muslim', 'illustration_url': null, 'month': 0},
    {'id': 'e2', 'key': 'selapanan', 'name': 'Selapanan', 'when_label': 'hari ke-35', 'note': 'Tradisi Jawa', 'illustration_url': null, 'month': 1},
    {'id': 'e3', 'key': 'cukur_rambut', 'name': 'Cukur rambut', 'when_label': 'bulan pertama', 'note': 'Banyak keluarga', 'illustration_url': null, 'month': 0},
    {'id': 'e4', 'key': 'telonan', 'name': 'Nyelangkatan / Telonan', 'when_label': '3 bln', 'note': 'Bali / Jawa', 'illustration_url': null, 'month': 3},
    {'id': 'e5', 'key': 'tedhak_siten', 'name': 'Tedhak siten', 'when_label': 'sekitar 7–8 bulan', 'note': 'Tradisi Jawa, turun tanah', 'illustration_url': null, 'month': 7},
    {'id': 'e6', 'key': 'ultah_1', 'name': 'Ulang tahun ke-1', 'when_label': '12 bulan', 'note': 'Semua keluarga', 'illustration_url': null, 'month': 12},
  ],
  'themes': [
    {'id': 't1', 'key': 'krem', 'name': 'Krem', 'bg': '#FFF8F1', 'ink': '#231F1C', 'accent': '#C8581A', 'sticker_set': 'angka', 'tier': 'free'},
    {'id': 't2', 'key': 'langit', 'name': 'Langit', 'bg': '#E3EEFA', 'ink': '#1F3550', 'accent': '#33506E', 'sticker_set': 'angka', 'tier': 'free'},
    {'id': 't3', 'key': 'malam', 'name': 'Malam', 'bg': '#2B2440', 'ink': '#FFFFFF', 'accent': '#E39A5B', 'sticker_set': 'bulan_bintang', 'tier': 'premium'},
    {'id': 't4', 'key': 'kebun', 'name': 'Kebun', 'bg': '#E6F2D8', 'ink': '#24461A', 'accent': '#3F7A1F', 'sticker_set': 'daun', 'tier': 'premium'},
    {'id': 't5', 'key': 'tradisi', 'name': 'Tradisi', 'bg': '#FFF3D1', 'ink': '#231F1C', 'accent': '#8A6400', 'sticker_set': 'acara', 'tier': 'free'},
    {'id': 't6', 'key': 'ulang_tahun', 'name': 'Ulang tahun', 'bg': '#F3E7FA', 'ink': '#231F1C', 'accent': '#6A3F8A', 'sticker_set': 'kue', 'tier': 'free'},
  ],
  'map_themes': [
    {
      'year': 1, 'name': 'Kebun', 'landmark_label': 'Ulang tahun ke-1', 'sky': '#CFEAF7', 'path': '#F6E6C8', 'path_edge': '#E9D3AE', 'path_done': '#F3C99A',
      'scenery_url': 'https://media.haloarunika.com/momen/map/year-1/scenery.svg',
      'cloud_url': 'https://media.haloarunika.com/momen/map/year-1/cloud.svg',
      'butterfly_url': 'https://media.haloarunika.com/momen/map/year-1/butterfly.svg',
      'balloons_url': 'https://media.haloarunika.com/momen/map/year-1/balloons.svg',
      'landmark_url': 'https://media.haloarunika.com/momen/map/year-1/landmark.svg',
    },
    {
      'year': 2, 'name': 'Taman sore', 'landmark_label': 'Ulang tahun ke-2', 'sky': '#FDE3C8', 'path': '#FBEBC9', 'path_edge': '#E8C995', 'path_done': '#F0B98A',
      'scenery_url': 'https://media.haloarunika.com/momen/map/year-2/scenery.svg',
      'cloud_url': 'https://media.haloarunika.com/momen/map/year-2/cloud.svg',
      'butterfly_url': 'https://media.haloarunika.com/momen/map/year-2/butterfly.svg',
      'balloons_url': 'https://media.haloarunika.com/momen/map/year-2/balloons.svg',
      'landmark_url': 'https://media.haloarunika.com/momen/map/year-2/landmark.svg',
    },
  ],
};
