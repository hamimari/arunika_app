import 'package:arunika_app/features/momen/bloc/momen_setup_cubit.dart';
import 'package:arunika_app/features/momen/ui/momen_widgets.dart';
import 'package:arunika_app/features/report/ui/report_colors.dart';
import 'package:arunika_app/features/report/ui/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Recovery with the 24 words, or with Google Drive and the PIN Momen.
class RecoverScreen extends StatefulWidget {
  const RecoverScreen({super.key});

  @override
  State<RecoverScreen> createState() => _RecoverScreenState();
}

class _RecoverScreenState extends State<RecoverScreen> {
  final _words = TextEditingController();
  final _pin = TextEditingController();
  bool _drive = false;

  @override
  void dispose() {
    _words.dispose();
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<MomenSetupCubit, MomenSetupState>(
    listener: (context, s) {
      if (s.step == MomenSetupStep.ready) Navigator.of(context).maybePop();
    },
    builder: (context, s) => MomenPage(
      title: 'Pulihkan Momen',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_drive) ...[
            Text('Masukkan 24 kata kode pemulihan', style: reportText(15, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: _words,
              minLines: 4,
              maxLines: 6,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'kata1 kata2 kata3 …'),
            ),
          ] else ...[
            Text('PIN Momen (6 angka)', style: reportText(15, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: _pin,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
          if (s.message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.message!, style: reportText(13, color: ReportColors.danger, weight: FontWeight.w600)),
            ),
          const SizedBox(height: 12),
          MomenButton(
            s.busy ? 'Memeriksa…' : 'Pulihkan',
            onTap: s.busy
                ? null
                : () => _drive
                      ? context.read<MomenSetupCubit>().recoverWithPin(_pin.text.trim())
                      : context.read<MomenSetupCubit>().recoverWithCode(_words.text),
          ),
          const SizedBox(height: 8),
          if (context.read<MomenSetupCubit>().drive != null)
            MomenButton(
              _drive ? 'Pakai kode pemulihan' : 'Pulihkan dari Google Drive',
              primary: false,
              onTap: () async {
                if (!_drive) {
                  final email = await context.read<MomenSetupCubit>().drive!.auth.connect();
                  if (email == null) return;
                }
                setState(() => _drive = !_drive);
              },
            ),
        ],
      ),
    ),
  );
}
