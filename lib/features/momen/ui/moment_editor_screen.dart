import 'dart:io';

import 'package:arunika_app/features/momen/bloc/moment_editor_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_media_store.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/momen/ui/voice_note.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';

/// "Momen baru untuk {nama}" / "Ubah momen" (design MtTambah).
class MomentEditorScreen extends StatefulWidget {
  final MomenContent content;
  final MomenMediaStore mediaStore;
  final Future<bool> Function()? lockSupported;
  final ImagePicker? picker;

  const MomentEditorScreen({
    super.key,
    required this.content,
    required this.mediaStore,
    this.lockSupported,
    this.picker,
  });

  @override
  State<MomentEditorScreen> createState() => _MomentEditorScreenState();
}

class _MomentEditorScreenState extends State<MomentEditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late final TextEditingController _food;
  late final TextEditingController _other;
  bool _lockOk = true;
  late final ImagePicker _picker = widget.picker ?? ImagePicker();

  @override
  void initState() {
    super.initState();
    final s = context.read<MomentEditorCubit>().state;
    _title = TextEditingController(text: s.title);
    _note = TextEditingController(text: s.note);
    _food = TextEditingController(text: s.food);
    _other = TextEditingController(text: s.eventKey == '' ? (s.eventName ?? '') : '');
    (widget.lockSupported ?? LocalAuthentication().isDeviceSupported)().then((v) {
      if (mounted) setState(() => _lockOk = v);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s2 = context.read<MomentEditorCubit>().state;
      _title.text = s2.title;
      _note.text = s2.note;
      _food.text = s2.food;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _food.dispose();
    _other.dispose();
    super.dispose();
  }

  Future<void> _addSheet() async {
    final cubit = context.read<MomentEditorCubit>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Ambil foto'), onTap: () => Navigator.pop(c, 'camera')),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Dari galeri'), onTap: () => Navigator.pop(c, 'gallery')),
            ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('Video'), onTap: () => Navigator.pop(c, 'video')),
          ],
        ),
      ),
    );
    if (choice == null) return;
    switch (choice) {
      case 'camera':
        final x = await _picker.pickImage(source: ImageSource.camera);
        if (x != null) await cubit.addPhotos([await x.readAsBytes()]);
      case 'gallery':
        final room = MomentEditorCubit.maxPhotos - cubit.state.photos.length;
        if (room <= 0) {
          await cubit.addPhotos(const [], overLimit: true);
          break;
        }
        final xs = room == 1
            ? [?await _picker.pickImage(source: ImageSource.gallery)]
            : await _picker.pickMultiImage(limit: room);
        if (xs.isNotEmpty) {
          await cubit.addPhotos([for (final x in xs) await x.readAsBytes()], fromGallery: true);
        }
      case 'video':
        final x = await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 30));
        if (x != null) await cubit.addVideo(File(x.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MomentEditorCubit>();
    final name = cubit.child.name;
    return BlocConsumer<MomentEditorCubit, EditorState>(
      listenWhen: (a, b) => a.message != b.message || a.saved != b.saved,
      listener: (context, s) {
        if (s.message != null) momenSnack(context, s.message!);
        if (s.saved) Navigator.of(context).pop(s.showDriveNudge ? 'nudge' : true);
      },
      builder: (context, s) {
        final age = MomenAge.of(cubit.child.birth, s.date);
        return MomenPage(
          title: s.editing ? 'Ubah momen' : 'Momen baru untuk $name',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PhotoStrip(
                state: s,
                store: widget.mediaStore,
                onAdd: _addSheet,
                onRemovePhoto: cubit.removePhoto,
                onRemoveVideo: cubit.removeVideo,
                onCover: cubit.makeCover,
              ),
              const SizedBox(height: 6),
              Text(
                'Sampai 5 foto atau 1 video 30 detik. Foto disimpan di HP ini, tidak dikirim ke server arunika.',
                style: reportText(12, color: ReportColors.muted),
              ),
              const MomenLabel('Jenis momen'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in const [
                    (MomentTag.milestone, 'Milestone'),
                    (MomentTag.bebas, 'Momen bebas'),
                    (MomentTag.mpasi, 'MPASI pertama'),
                    (MomentTag.tradisi, 'Tradisi & acara'),
                    (MomentTag.bulanan, 'Foto bulanan'),
                    (MomentTag.ukur, 'Pengukuran'),
                  ])
                    ChoiceChip(
                      label: Text(t.$2),
                      selected: s.tag == t.$1,
                      selectedColor: const Color(0xFF231F1C),
                      labelStyle: reportText(13, color: s.tag == t.$1 ? Colors.white : ReportColors.tipText, weight: FontWeight.w600),
                      onSelected: (_) => cubit.setTag(t.$1),
                    ),
                ],
              ),
              ..._tagFields(context, s),
              const MomenLabel('Judul'),
              TextField(
                controller: _title,
                maxLength: MomentEditorCubit.maxTitle,
                onChanged: cubit.setTitle,
                decoration: InputDecoration(border: const OutlineInputBorder(), errorText: s.errors['title'], hintText: 'Judul momen'),
              ),
              const MomenLabel('Cerita singkat (boleh kosong)'),
              TextField(
                controller: _note,
                maxLines: 4,
                maxLength: MomentEditorCubit.maxNote,
                onChanged: cubit.setNote,
                decoration: InputDecoration(border: const OutlineInputBorder(), errorText: s.errors['note']),
              ),
              const MomenLabel('Rekam suara (sampai 1 menit)'),
              FutureBuilder<String>(
                future: widget.mediaStore.voicePath(cubit.momentId),
                builder: (context, snap) => VoiceRecorderField(
                  path: snap.data ?? '',
                  current: s.voice == null ? null : widget.mediaStore.fileFor(s.voice!),
                  currentMs: s.voice?.durationMs ?? 0,
                  onRecorded: cubit.setVoice,
                  onDelete: cubit.removeVoice,
                ),
              ),
              const MomenLabel('Tanggal'),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: s.errors.containsKey('date') ? ReportColors.danger : MomenColors.border),
                ),
                tileColor: Colors.white,
                title: Text(MomenAge.dateLabel(s.date), style: reportText(15, weight: FontWeight.w700)),
                subtitle: Text(
                  '$name ${age.longLabel}${s.dateFromPhoto ? ' · dari tanggal foto' : ''}',
                  style: reportText(12, color: ReportColors.muted),
                ),
                trailing: Text('Ubah', style: reportText(14, color: ReportColors.link, weight: FontWeight.w600)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: s.date.isBefore(cubit.child.birth) ? cubit.child.birth : s.date,
                    firstDate: cubit.child.birth,
                    lastDate: cubit.today,
                  );
                  if (d != null) cubit.setDate(d);
                },
              ),
              if (s.errors['date'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(s.errors['date']!, style: reportText(12, color: ReportColors.danger, weight: FontWeight.w600)),
                ),
              const SizedBox(height: 8),
              MomenSwitchRow(
                title: 'Kunci momen ini',
                subtitle: _lockOk
                    ? 'Butuh PIN untuk dibuka. Tidak muncul di kartu bagikan atau slideshow anak.'
                    : 'Aktifkan kunci layar HP untuk mengunci momen',
                value: s.locked && _lockOk,
                onChanged: _lockOk ? cubit.setLocked : null,
              ),
              MomenSwitchRow(
                title: 'Boleh dilihat $name nanti',
                subtitle: 'Masuk slideshow "Waktu aku masih bayi" di Mode Anak mulai usia 3 tahun.',
                value: s.visibleToChild,
                onChanged: cubit.setVisible,
              ),
              const SizedBox(height: 4),
              Text('Hanya Bunda dan Ayah yang bisa melihat dan menambah momen.', style: reportText(12, color: ReportColors.muted)),
              const SizedBox(height: 14),
              MomenButton(s.saving ? 'Menyimpan…' : 'Simpan momen', onTap: s.saving ? null : cubit.save),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _tagFields(BuildContext context, EditorState s) {
    final cubit = context.read<MomentEditorCubit>();
    switch (s.tag) {
      case MomentTag.milestone:
        final months = MomenAge.of(cubit.child.birth, s.date).months;
        final options = widget.content.milestonesFor(months);
        return [
          const MomenLabel('Milestone yang tercapai'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in options)
                ChoiceChip(
                  label: Text(o.milestoneLabel!),
                  selected: s.milestoneLabel == o.milestoneLabel,
                  onSelected: (_) => cubit.setMilestone(o.milestoneLabel),
                ),
              ActionChip(
                label: const Text('Tulis sendiri'),
                onPressed: () async {
                  final text = await _ask(context, 'Milestone yang tercapai');
                  if (text != null && text.trim().isNotEmpty) cubit.setMilestone(text.trim());
                },
              ),
            ],
          ),
          if (s.milestoneLabel != null && !options.any((o) => o.milestoneLabel == s.milestoneLabel))
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.milestoneLabel!, style: reportText(13, weight: FontWeight.w600))),
        ];
      case MomentTag.tradisi:
        return [
          const MomenLabel('Pilih acara'),
          for (final e in widget.content.events.where((e) => e.key != 'lain'))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(s.eventKey == e.key ? Icons.radio_button_checked : Icons.radio_button_off, color: MomenColors.brand),
              title: Text(e.name, style: reportText(14, weight: FontWeight.w600)),
              subtitle: Text(e.whenLabel, style: reportText(12, color: ReportColors.muted)),
              onTap: () => cubit.setEvent(key: e.key, name: e.name),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(s.eventKey == '' ? Icons.radio_button_checked : Icons.radio_button_off, color: MomenColors.brand),
            title: Text('Acara lain', style: reportText(14, weight: FontWeight.w600)),
            onTap: () => cubit.setEvent(key: '', name: _other.text),
          ),
          if (s.eventKey == '')
            TextField(
              controller: _other,
              onChanged: (v) => cubit.setEvent(key: '', name: v),
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Nama acara'),
            ),
          if (s.errors['event'] != null)
            Text(s.errors['event']!, style: reportText(12, color: ReportColors.danger, weight: FontWeight.w600)),
          Text(
            'Kartu acara memakai ilustrasi khusus. Daftar acara bisa dihapus atau diganti sesuai kebiasaan keluarga.',
            style: reportText(12, color: ReportColors.muted),
          ),
        ];
      case MomentTag.mpasi:
        return [
          const MomenLabel('Makanan pertama'),
          TextField(
            controller: _food,
            onChanged: cubit.setFood,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Misalnya bubur beras'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final r in const [(Reaction.suka, 'Suka'), (Reaction.biasa, 'Biasa'), (Reaction.menolak, 'Menolak')])
                ChoiceChip(
                  label: Text(r.$2),
                  selected: s.reaction == r.$1,
                  onSelected: (_) => cubit.setReaction(s.reaction == r.$1 ? null : r.$1),
                ),
            ],
          ),
        ];
      default:
        return const [];
    }
  }

  Future<String?> _ask(BuildContext context, String title) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Simpan')),
        ],
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  final EditorState state;
  final MomenMediaStore store;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemovePhoto;
  final VoidCallback onRemoveVideo;
  final ValueChanged<int> onCover;

  const _PhotoStrip({
    required this.state,
    required this.store,
    required this.onAdd,
    required this.onRemovePhoto,
    required this.onRemoveVideo,
    required this.onCover,
  });

  @override
  Widget build(BuildContext context) {
    Widget tile(Widget child, {String? badge, VoidCallback? onRemove, VoidCallback? onTap}) => GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 96, height: 96, child: child)),
          if (badge != null)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xB8231F1C), borderRadius: BorderRadius.circular(999)),
                child: Text(badge, style: reportText(10, color: Colors.white, weight: FontWeight.w600)),
              ),
            ),
          if (onRemove != null)
            Positioned(
              right: 2,
              top: 2,
              child: InkWell(
                onTap: onRemove,
                child: const CircleAvatar(radius: 11, backgroundColor: Color(0xB8231F1C), child: Icon(Icons.close, size: 14, color: Colors.white)),
              ),
            ),
        ],
      ),
    );

    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < state.photos.length; i++) ...[
            tile(
              store.thumbFor(state.photos[i]) == null
                  ? Container(color: MomenColors.photoBg)
                  : Image.file(store.thumbFor(state.photos[i])!, fit: BoxFit.cover),
              badge: i == 0 ? 'Sampul' : null,
              onRemove: () => onRemovePhoto(state.photos[i].n),
              onTap: i == 0 ? null : () => onCover(state.photos[i].n),
            ),
            const SizedBox(width: 8),
          ],
          if (state.video != null) ...[
            tile(Container(color: MomenColors.photoBg, child: const Icon(Icons.play_circle_outline, size: 36, color: MomenColors.photoInk)),
                badge: 'Video', onRemove: onRemoveVideo),
            const SizedBox(width: 8),
          ],
          if (state.photos.length < MomentEditorCubit.maxPhotos && state.video == null)
            GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MomenColors.brand, width: 1.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined, color: MomenColors.brand),
                    const SizedBox(height: 4),
                    Text('Foto', style: reportText(12, color: MomenColors.brand, weight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
