import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:flutter/material.dart';

import '../data/map_store.dart';
import '../data/map_sync.dart';
import '../data/pack_cache.dart';
import '../data/pp_api.dart';
import '../data/pp_family.dart';
import '../data/pp_ids.dart';
import '../data/pp_models.dart';
import '../domain/map_doc.dart';
import 'pp_gambar_page.dart';
import 'pp_navigation.dart';
import 'pp_strings.dart';
import 'pp_theme.dart';

/// "Peta baru" (design p08): where the family plays, and the map's name.
class PpBaruPage extends StatefulWidget {
  /// Free accounts keep this many maps (design D-LIMITS).
  static const freeMaps = 2;

  const PpBaruPage({super.key});

  static const _cards = {
    'rumah_halaman': 'Main di dalam rumah dan di halaman',
    'dalam_rumah': 'Cocok untuk apartemen atau saat hujan',
    'halaman': 'Main di luar, dekat rumah',
    'sekolah': 'Kelas dan halaman sekolah, bersama guru',
  };

  static String defaultName(String template, String nickname) {
    final name = switch (template) {
      'dalam_rumah' => 'Apartemen $nickname',
      'halaman' => 'Taman dekat rumah',
      'sekolah' => 'TK $nickname',
      _ => 'Rumah $nickname',
    };
    return name.length > 40 ? name.substring(0, 40) : name;
  }

  @override
  State<PpBaruPage> createState() => _PpBaruPageState();
}

class _PpBaruPageState extends State<PpBaruPage> {
  final _name = TextEditingController();
  PpFamily _family = const PpFamily();
  List<PpTemplate> _templates = const [];
  Set<String> _locked = const {};
  int _maps = 0;
  String _selected = 'rumah_halaman';
  bool _loading = true;
  bool _creating = false;
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final family = await locator<PpFamilySource>().load();
    final pack = await locator<PackCache>().current();
    final maps = (await locator<MapStore>().all()).length;
    if (!mounted) return;
    setState(() {
      _family = family;
      _templates = pack.templates;
      _maps = maps;
      _locked = {
        for (final t in pack.templates)
          if (t.premium && !family.premium) t.id,
      };
      _loading = false;
      _name.text = PpBaruPage.defaultName(_selected, family.nickname);
    });
    // The server knows best what this account may use.
    try {
      final remote = await locator<PpApi>().templates();
      if (!mounted) return;
      setState(() {
        _locked = {
          for (final t in remote)
            if (t.locked) t.id,
        };
      });
    } on PpApiError {
      // Offline: the cached profile decides.
    }
  }

  void _pick(String id) {
    if (_locked.contains(id)) {
      openPremium(context);
      return;
    }
    setState(() {
      _selected = id;
      if (!_edited) {
        _name.text = PpBaruPage.defaultName(id, _family.nickname);
      }
    });
  }

  bool get _full => !_family.premium && _maps >= PpBaruPage.freeMaps;

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty || name.length > 40) {
      ppSnack(context, 'Beri nama peta dulu (1–40 huruf).');
      return;
    }
    PpTemplate? template;
    for (final t in _templates) {
      if (t.id == _selected) template = t;
    }
    if (template?.doc == null || _creating) return;
    setState(() => _creating = true);
    final pack = await locator<PackCache>().current();
    final doc = MapDoc.fromJson({
      ...template!.doc!,
      'map_id': uuidV4(),
      'name': name,
      'pack': {'id': 'komponen', 'version': pack.version},
    });
    await locator<MapStore>().create(doc, childId: _family.childId);
    locator<MapSync>().syncMap(doc.mapId).ignore();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'pp-gambar'),
        builder: (_) => PpGambarPage(mapId: doc.mapId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const PpStatusPage(title: 'Peta baru');
    return Scaffold(
      backgroundColor: PpColors.page,
      appBar: ppAppBar(
        'Peta baru',
        subtitle: 'Gambar bersama ${_family.nickname}',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Di mana kita bermain?',
            style: ppText(16, weight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final t in _templates) _card(t),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('pp-map-name'),
            controller: _name,
            maxLength: 40,
            onChanged: (_) => _edited = true,
            decoration: InputDecoration(
              labelText: 'Nama peta',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_full) ...[
            PpCard(
              color: PpColors.tint,
              child: Column(
                children: [
                  const Icon(Icons.lock_rounded, color: PpColors.ink),
                  Text(
                    'Peta gratis sudah penuh (2 peta).',
                    textAlign: TextAlign.center,
                    style: ppText(13),
                  ),
                  const SizedBox(height: 8),
                  PpOutlineButton(
                    label: PpStrings.askParent,
                    onPressed: () => openPremium(context),
                  ),
                ],
              ),
            ),
          ] else
            PpButton(
              label: 'Mulai menggambar bersama',
              onPressed: _creating ? null : _create,
            ),
        ],
      ),
    );
  }

  Widget _card(PpTemplate t) {
    final selected = t.id == _selected;
    final locked = _locked.contains(t.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        label: locked ? '${t.name}, terkunci, ${PpStrings.askParent}' : t.name,
        child: InkWell(
          key: ValueKey('pp-template-${t.id}'),
          borderRadius: BorderRadius.circular(24),
          onTap: () => _pick(t.id),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? PpColors.tint : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected ? PpColors.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t.name,
                            style: ppText(14, weight: FontWeight.w700),
                          ),
                          if (t.id == 'rumah_halaman') _badge('Disarankan'),
                        ],
                      ),
                      Text(
                        PpBaruPage._cards[t.id] ?? t.description,
                        style: ppText(12, color: AppColors.textMedium),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final l in t.layers)
                            _badge(PpStrings.layerName(l)),
                        ],
                      ),
                      if (locked)
                        Text(
                          PpStrings.askParent,
                          style: ppText(12, color: PpColors.ink),
                        ),
                    ],
                  ),
                ),
                if (locked) const Icon(Icons.lock_rounded, color: PpColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: PpColors.tint,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: PpColors.ink.withValues(alpha: 0.3)),
    ),
    child: Text(text, style: ppText(10, color: PpColors.ink)),
  );
}
