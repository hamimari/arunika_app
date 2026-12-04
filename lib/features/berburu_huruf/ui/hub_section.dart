import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/logger/app_logger.dart';
import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/mlkit_recognizer.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_session.dart';
import 'package:arunika_app/features/berburu_huruf/ui/bh_widgets.dart';
import 'package:arunika_app/features/berburu_huruf/ui/camera_view.dart';
import 'package:arunika_app/features/berburu_huruf/ui/kamus_screen.dart';
import 'package:arunika_app/features/berburu_huruf/ui/mission_screen.dart';
import 'package:arunika_app/features/berburu_huruf/ui/paywall_sheet.dart';
import 'package:arunika_app/features/report/ui/huruf_report_screen.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_audio.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:arunika_app/presentation/screens/widgets/parental_gate_guard.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Builds the hub's session; replaced in widget tests.
typedef BhSessionLoader = Future<BhSession?> Function(String childId);

Future<BhSession?> loadBhSession(String childId) async {
  final repository = locator<BhRepository>();
  await repository.flush(childId);
  final results = await Future.wait([
    repository.syncPack(),
    repository.quota(childId),
  ]);
  final profile = await LocalProfileStorage.get();
  var name = 'si kecil';
  for (final c in profile?.children ?? const []) {
    if (c.id == childId) name = c.name;
  }
  final settings = await repository.settings(childId);
  late final BhSession session;
  return session = BhSession(
    repository: repository,
    recognizer: MlKitRecognizer(),
    audio: JustAudioHurufAudio(),
    viewfinder: (onPhoto) => CameraView(onPhoto: onPhoto),
    openPaywall: (context) async {
      final go = await showBhPaywall(
        context,
        childName: name,
        quotaUsed: session.quota.remaining == 0,
      );
      if (go && context.mounted) await GoRouter.of(context).push('/premium');
    },
    childId: childId,
    childName: name,
    pack: results[0] as BhPack,
    quota: results[1] as BhQuota,
    level: settings.level,
    english: settings.english,
  );
}

/// Today's mission letter: the first letter without a Kamus word, moving on
/// each day once every letter has one.
String? missionLetter(BhPack pack, Set<String> done, DateTime now) {
  final letters = pack.letters;
  if (letters.isEmpty) return null;
  final open = letters.where((l) => !done.contains(l)).toList();
  final from = open.isEmpty ? letters : open;
  return from[now.difference(DateTime(2026)).inDays.abs() % from.length];
}

/// The mission card and Kamus strip at the top of Belajar Huruf. Shows
/// nothing until the bank has words.
class BhHubSection extends StatefulWidget {
  final String childId;
  final BhSessionLoader loader;

  /// Tells the grid which letters have Kamus words.
  final ValueChanged<Set<String>>? onKamusLetters;

  const BhHubSection({
    super.key,
    required this.childId,
    this.loader = loadBhSession,
    this.onKamusLetters,
  });

  @override
  State<BhHubSection> createState() => _BhHubSectionState();
}

class _BhHubSectionState extends State<BhHubSection> {
  BhSession? _session;
  List<BhKamusEntry> _kamus = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final session = await widget.loader(widget.childId);
      if (session == null) return;
      final kamus = await session.repository.kamus(widget.childId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _kamus = kamus;
      });
      widget.onKamusLetters?.call({for (final e in kamus) e.letter});
    } catch (e) {
      AppLogger.warning('Berburu hub not loaded', name: 'Berburu', error: e);
    }
  }

  Future<void> _push(String name, Widget screen) async {
    await Navigator.of(context).push(bhRoute(name, screen));
    // Quota and Kamus may have changed.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    if (s == null) return const SizedBox.shrink();
    final done = {for (final e in _kamus) e.letter};
    final letter = missionLetter(s.pack, done, DateTime.now());
    if (letter == null) return const SizedBox.shrink();
    final premium = s.quota.premium;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          BhCard(
            color: AppColors.ctaRustSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Berburu Huruf', style: bhMuted())),
                    Text(premium ? 'Premium' : 'Gratis', style: bhMuted()),
                  ],
                ),
                Text(
                  'Misi hari ini: cari benda yang dimulai dengan $letter',
                  style: AppTextStyles.heading.copyWith(fontSize: 18),
                ),
                const Text('… ada di rumahmu?'),
                const SizedBox(height: 10),
                BhButton(
                  'Mulai berburu',
                  onPressed: () => _push(
                    'bh-mission',
                    MissionScreen(session: s, letter: letter),
                  ),
                ),
                if (!premium)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      s.quota.remaining > 0
                          ? 'Gratis 1 kali hari ini'
                          : 'Jatah gratis hari ini sudah dipakai',
                      style: bhMuted(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: HurufColors.mint,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
              title: const Text('Kamus Rumahku'),
              subtitle: Text('${done.length} huruf · ${_kamus.length} benda'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _push('bh-kamus', KamusScreen(session: s)),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'bh-laporan'),
                  builder: (_) => ParentalGateGuard(
                    child: HurufReportScreen(childName: s.childName),
                  ),
                ),
              ),
              child: const Text('Laporan untuk orang tua'),
            ),
          ),
        ],
      ),
    );
  }
}
