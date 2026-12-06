import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/features/momen/bloc/letter_cubit.dart';
import 'package:arunika_app/features/momen/crypto/momen_crypto.dart';
import 'package:arunika_app/features/momen/crypto/momen_keyring.dart';
import 'package:arunika_app/features/momen/data/momen_age.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_models.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/ui/momen_colors.dart';
import 'package:arunika_app/features/momen/ui/momen_nav.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

LetterCubit buildLetterCubit() => LetterCubit(
  repo: locator<MomenRepository>(),
  api: locator<MomenApi>(),
  keyring: locator<MomenKeyring>(),
  crypto: locator<MomenCrypto>(),
  events: locator<MomenEventQueue>(),
);

/// "Surat untuk {nama}" (design MtSurat).
class LettersScreen extends StatelessWidget {
  final LetterCubit? cubit;
  const LettersScreen({super.key, this.cubit});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => (cubit ?? buildLetterCubit())..load(),
    child: const _LettersBody(),
  );
}

class _LettersBody extends StatelessWidget {
  const _LettersBody();

  @override
  Widget build(BuildContext context) => BlocBuilder<LetterCubit, LetterState>(
    builder: (context, s) {
      final cubit = context.read<LetterCubit>();
      final child = s.child;
      if (!s.loaded || child == null) {
        return const MomenPage(title: 'Surat', child: Center(child: CircularProgressIndicator()));
      }
      final name = child.name;
      return MomenPage(
        title: 'Surat untuk $name',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tulis sekarang, dibuka saat $name besar', style: reportText(18, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Surat disegel sampai tanggal yang Bunda pilih. Sebelum itu, hanya penulisnya yang bisa membaca ulang.',
              style: reportText(13, color: ReportColors.muted),
            ),
            const SizedBox(height: 14),
            for (final l in s.letters)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => pushMomen(context, LetterReadScreen(letter: l, cubit: cubit)),
                  child: ReportCard(
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: const Color(0xFFF3E7FA), borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.mail_outline, color: MomenColors.letter),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.letter!.title, style: reportText(14, weight: FontWeight.w700)),
                              Text(
                                'dari ${l.letter!.authorLabel.display} · ditulis ${MomenAge.dateLabel(l.letter!.writtenAt)}',
                                style: reportText(12, color: ReportColors.muted),
                              ),
                              Text(
                                'Dibuka ${MomenAge.dateLabel(l.letter!.openOn)} · ${cubit.untilLabel(l.letter!.openOn)}',
                                style: reportText(12, color: MomenColors.letter, weight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            MomenButton('Tulis surat baru', icon: Icons.edit_outlined, onTap: () => pushMomen(context, LetterWriteScreen(cubit: cubit))),
            const SizedBox(height: 10),
            Text(
              'Surat disimpan bersama momen dan ikut dicadangkan ke Google Drive keluarga.',
              style: reportText(11, color: ReportColors.muted),
            ),
          ],
        ),
      );
    },
  );
}

class LetterWriteScreen extends StatefulWidget {
  final LetterCubit cubit;
  const LetterWriteScreen({super.key, required this.cubit});

  @override
  State<LetterWriteScreen> createState() => _LetterWriteScreenState();
}

class _LetterWriteScreenState extends State<LetterWriteScreen> {
  String _rule = 'age1';
  DateTime? _custom;
  final _title = TextEditingController();
  final _text = TextEditingController();
  bool _titleEdited = false;
  bool _saving = false;
  String? _error;

  LetterCubit get cubit => widget.cubit;

  DateTime? get _openOn {
    final child = cubit.state.child;
    if (child == null) return null;
    return _rule == 'date' ? _custom : cubit.openDateFor(_rule, child.birth);
  }

  void _syncTitle() {
    final child = cubit.state.child!;
    final on = _openOn;
    if (!_titleEdited && on != null) {
      _title.text = LetterCubit.defaultTitle(child.name, _rule, on, child.birth);
    }
  }

  @override
  void initState() {
    super.initState();
    final child = cubit.state.child;
    // First rule that is still in the future.
    for (final r in const ['age1', 'age5', 'age17']) {
      if (child != null && cubit.openDateFor(r, child.birth) != null) {
        _rule = r;
        break;
      }
    }
    _syncTitle();
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _seal() async {
    final on = _openOn;
    if (on == null) {
      setState(() => _error = 'Pilih kapan surat dibuka');
      return;
    }
    if (_text.text.trim().isEmpty) {
      setState(() => _error = 'Isi surat belum ditulis');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await cubit.seal(title: _title.text.trim().isEmpty ? 'Surat' : _title.text, text: _text.text.trim(), rule: _rule, openOn: on);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Surat belum bisa disegel. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = cubit.state.child!;
    final me = cubit.state.me ?? AuthorLabel.bunda;
    final on = _openOn;
    return MomenPage(
      title: 'Surat baru',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dibuka saat ${child.name} berusia', style: reportText(15, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final r in const [('age1', '1 tahun'), ('age5', '5 tahun'), ('age17', '17 tahun')])
                ChoiceChip(
                  label: Text(r.$2),
                  selected: _rule == r.$1,
                  onSelected: cubit.openDateFor(r.$1, child.birth) == null
                      ? null
                      : (_) => setState(() {
                          _rule = r.$1;
                          _syncTitle();
                        }),
                ),
              ChoiceChip(
                label: Text(_rule == 'date' && _custom != null ? MomenAge.dateLabel(_custom!) : 'Lain'),
                selected: _rule == 'date',
                onSelected: (_) async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: cubit.today.add(const Duration(days: 365)),
                    firstDate: cubit.today.add(const Duration(days: 1)),
                    lastDate: DateTime(cubit.today.year + 40),
                  );
                  if (d != null) {
                    setState(() {
                      _rule = 'date';
                      _custom = d;
                      _syncTitle();
                    });
                  }
                },
              ),
            ],
          ),
          if (on != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Dibuka ${MomenAge.dateLabel(on)}', style: reportText(13, color: MomenColors.letter, weight: FontWeight.w600)),
            ),
          const MomenLabel('Judul'),
          TextField(
            controller: _title,
            onChanged: (_) => _titleEdited = true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const MomenLabel('Isi surat'),
          TextField(
            controller: _text,
            maxLines: 10,
            maxLength: LetterCubit.maxText,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Tulis untuk masa depan…'),
          ),
          const SizedBox(height: 8),
          Text(
            'Sebelum tanggal buka, hanya penulis (${me.display}) yang bisa membaca ulang atau mengubah surat ini. ${me.other.display} hanya melihat amplopnya.',
            style: reportText(12, color: ReportColors.muted),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: reportText(13, color: ReportColors.danger, weight: FontWeight.w600))),
          const SizedBox(height: 14),
          MomenButton(_saving ? 'Menyegel…' : 'Segel surat', onTap: _saving ? null : _seal),
        ],
      ),
    );
  }
}

class LetterReadScreen extends StatefulWidget {
  final Moment letter;
  final LetterCubit cubit;
  const LetterReadScreen({super.key, required this.letter, required this.cubit});

  @override
  State<LetterReadScreen> createState() => _LetterReadScreenState();
}

class _LetterReadScreenState extends State<LetterReadScreen> {
  late final Future<LetterOpen> _open = widget.cubit.open(widget.letter);

  @override
  Widget build(BuildContext context) {
    final env = widget.letter.letter!;
    return MomenPage(
      title: 'Surat',
      child: FutureBuilder<LetterOpen>(
        future: _open,
        builder: (context, snap) {
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          final r = snap.data!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(env.title, style: reportText(20, weight: FontWeight.w700)),
              Text('dari ${env.authorLabel.display} · ditulis ${MomenAge.dateLabel(env.writtenAt)}', style: reportText(12, color: ReportColors.muted)),
              const SizedBox(height: 14),
              switch (r) {
                LetterOpened(:final text) => ReportCard(child: Text(text, style: reportText(15))),
                LetterStillSealed(:final openOn) => ReportCard(
                  child: Column(
                    children: [
                      const Icon(Icons.mail_lock_outlined, size: 48, color: MomenColors.letter),
                      const SizedBox(height: 8),
                      Text('Surat ini masih disegel', style: reportText(16, weight: FontWeight.w700)),
                      Text('Dibuka ${MomenAge.dateLabel(openOn)}', style: reportText(14, color: MomenColors.letter, weight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('Hanya HP penulis yang bisa membacanya sebelum tanggal itu.', textAlign: TextAlign.center, style: reportText(12, color: ReportColors.muted)),
                    ],
                  ),
                ),
                LetterUnavailable() => ReportCard(child: Text('Surat belum bisa dibuka di HP ini. Coba lagi setelah sinkron.', style: reportText(14))),
              },
            ],
          );
        },
      ),
    );
  }
}
