import 'dart:io';

import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/share_card_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/card_renderer.dart';
import 'package:arunika_app/features/momen/ui/moment_detail_screen.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/public_check_screen.dart';
import 'package:arunika_app/features/momen/ui/share_card.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

/// "Bagikan kartu" (designs MtKartu, MtBagikanPublik).
class ShareCardScreen extends StatefulWidget {
  final Moment moment;
  final MomenChild child;
  final List<MomentMedia> media;
  final MomenContent? content;
  final bool? premium;
  final bool? publicCheckOn;
  final CardRenderer renderer;
  final Future<void> Function(File)? shareOverride;
  final Future<void> Function(File)? saveOverride;

  const ShareCardScreen({
    super.key,
    required this.moment,
    required this.child,
    required this.media,
    this.content,
    this.premium,
    this.publicCheckOn,
    this.renderer = const CardRenderer(),
    this.shareOverride,
    this.saveOverride,
  });

  factory ShareCardScreen.forMoment(Moment m, MomenChild c, List<MomentMedia> media) =>
      ShareCardScreen(moment: m, child: c, media: media);

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  ShareCardCubit? _cubit;
  late MomenContent _content;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _content = widget.content ?? await locator<MomenContentRepository>().load();
    final premium = widget.premium ?? await MomenChild.isPremium();
    final check = widget.publicCheckOn ?? await ShareCardCubit.defaultPublicCheck(locator<MomenApi>(), widget.child.id);
    if (!mounted) return;
    setState(() {
      _cubit = ShareCardCubit(
        premium: premium,
        publicCheckOn: check,
        events: locator<MomenEventQueue>(),
        share: widget.shareOverride ?? (f) async {
          await Share.shareXFiles([XFile(f.path, mimeType: 'image/jpeg')]);
        },
        saveToGallery: widget.saveOverride ?? (f) async {
          if (!await Gal.hasPermission(toAlbum: false)) await Gal.requestPermission(toAlbum: false);
          await Gal.putImage(f.path);
        },
        initialTheme: widget.moment.body?.tag == MomentTag.tradisi
            ? 'tradisi'
            : (widget.moment.body?.tag == MomentTag.bulanan ? 'ulang_tahun' : 'krem'),
      );
    });
  }

  @override
  void dispose() {
    _cubit?.close();
    super.dispose();
  }

  File? get _photo {
    final store = locator<MomenMediaStore>();
    final p = widget.media.where((m) => m.kind == 'photo').firstOrNull;
    return p == null ? null : store.fileFor(p);
  }

  ShareCard _card(ShareCardState s, Size size, {String? sizeLine}) {
    final b = widget.moment.body!;
    final age = MomenAge.of(widget.child.birth, b.momentDate);
    final theme = _content.theme(s.themeKey);
    final events = _content.events.where((e) => e.key == b.eventKey).firstOrNull;
    return ShareCard(
      size: size,
      theme: theme,
      photo: b.locked ? null : _photo,
      nameLine: '${s.showName ? widget.child.name : 'Si kecil'} · ${age.cardLabel}',
      title: b.title,
      sizeLine: s.showSize ? sizeLine : null,
      monthBadge: b.tag == MomentTag.bulanan ? b.monthN : null,
      sticker: b.sticker,
      illustrationUrl: b.tag == MomentTag.tradisi ? events?.illustrationUrl : null,
    );
  }

  String? _sizeLine() {
    final growth = context.read<GrowthCubit?>();
    if (growth == null) return null;
    final near = nearestMeasurement(growth.state.measurements, widget.moment.body!.momentDate);
    return near == null ? null : measurementSummary(near);
  }

  Future<File?> _render(ShareCardState s) async {
    final photo = _photo;
    if (photo != null) await precacheImage(FileImage(photo), context);
    if (!mounted) return null;
    final card = _card(s, s.shape.logical, sizeLine: _sizeLine());
    final jpeg = await widget.renderer.renderJpeg(context, card, s.shape);
    return widget.renderer.toTempFile(jpeg);
  }

  Future<void> _share() async {
    final cubit = _cubit!;
    var s = cubit.state;
    if (s.needsCheck) {
      final ok = await pushMomen<bool>(
        context,
        PublicCheckScreen(targetLabel: s.target == ShareTarget.social ? 'Instagram atau TikTok' : 'aplikasi yang Bunda pilih'),
      );
      if (ok != true || !mounted) return;
      s = cubit.state;
    }
    final f = await _render(s);
    if (f != null) await cubit.shareFile(f);
  }

  Future<void> _save() async {
    final cubit = _cubit!;
    final f = await _render(cubit.state);
    if (f != null) await cubit.saveFile(f);
    if (mounted && cubit.state.error == null) momenSnack(context, 'Tersimpan di galeri');
  }

  @override
  Widget build(BuildContext context) {
    final cubit = _cubit;
    if (cubit == null) return const MomenPage(title: 'Bagikan kartu', child: Center(child: CircularProgressIndicator()));
    final name = widget.child.name;
    return BlocProvider.value(
      value: cubit,
      child: BlocBuilder<ShareCardCubit, ShareCardState>(
        builder: (context, s) => MomenPage(
          title: 'Bagikan kartu',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MomenLabel('Bagikan ke'),
              Row(
                children: [
                  for (final t in const [
                    (ShareTarget.wa, 'WhatsApp', 'Chat keluarga'),
                    (ShareTarget.social, 'Instagram / TikTok', 'Publik'),
                    (ShareTarget.other, 'Lainnya', 'Pilih aplikasi'),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          onTap: () => cubit.setTarget(t.$1),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: s.target == t.$1 ? const Color(0xFFFDEBDD) : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: s.target == t.$1 ? MomenColors.brand : MomenColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.$2, style: reportText(12, weight: FontWeight.w700)),
                                Text(t.$3, style: reportText(10, color: ReportColors.muted)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const MomenLabel('Bentuk'),
              Wrap(
                spacing: 8,
                children: [
                  for (final sh in CardShape.values)
                    ChoiceChip(label: Text(sh.label), selected: s.shape == sh, onSelected: (_) => cubit.setShape(sh)),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: FittedBox(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _card(s, Size(220, 220 * s.shape.height / s.shape.width), sizeLine: _sizeLine()),
                  ),
                ),
              ),
              if (s.isPublic) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: MomenColors.warnBg, borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bisa dilihat orang yang tidak dikenal', style: reportText(13, color: MomenColors.warnInk, weight: FontWeight.w700)),
                      Text(
                        'Untuk ${s.target == ShareTarget.social ? 'Instagram / TikTok' : 'aplikasi ini'}, nama lengkap dan tanggal lahir tidak pernah ikut. Lokasi foto selalu dihapus. Atur yang lain di bawah.',
                        style: reportText(12, color: MomenColors.warnInk),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              MomenSwitchRow(
                title: 'Tampilkan nama panggilan',
                subtitle: s.showName ? 'Nama panggilan saja, misalnya "$name".' : 'Diganti "Si kecil" di kartu.',
                value: s.showName,
                onChanged: cubit.setShowName,
              ),
              MomenSwitchRow(
                title: 'Tampilkan berat dan tinggi',
                subtitle: 'Mati sejak awal. Data kesehatan $name tetap pribadi.',
                value: s.showSize,
                onChanged: cubit.setShowSize,
              ),
              const MomenLabel('Tema'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in _content.themes)
                    GestureDetector(
                      onTap: () {
                        if (t.premium && !s.premium) {
                          context.push('/premium');
                        } else {
                          cubit.setTheme(t.key);
                        }
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: t.bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: s.themeKey == t.key ? MomenColors.brand : MomenColors.border, width: s.themeKey == t.key ? 2.5 : 1),
                            ),
                            child: t.premium && !s.premium ? Icon(Icons.lock_outline, size: 18, color: t.ink) : null,
                          ),
                          const SizedBox(height: 2),
                          Text(t.name, style: reportText(11)),
                        ],
                      ),
                    ),
                ],
              ),
              if (s.error != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.error!, style: reportText(12, color: ReportColors.danger))),
              const SizedBox(height: 16),
              MomenButton(
                s.rendering
                    ? 'Menyiapkan…'
                    : switch (s.target) {
                        ShareTarget.wa => 'Kirim lewat WhatsApp',
                        ShareTarget.social => 'Bagikan',
                        ShareTarget.other => 'Pilih aplikasi',
                      },
                onTap: s.rendering ? null : _share,
              ),
              const SizedBox(height: 8),
              MomenButton('Simpan ke galeri saja', primary: false, onTap: s.rendering ? null : _save),
              const SizedBox(height: 10),
              Text(
                'arunika tidak memposting apa pun. Kartu diserahkan ke aplikasi pilihan Bunda dan tidak disimpan di server arunika.',
                style: reportText(11, color: ReportColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
