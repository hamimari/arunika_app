import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/parent_gate/parent_gate_api.dart';
import 'package:flutter/material.dart';

/// Looks like `ParentalGateScreen`, with the question issued by the server.
/// Pops with the [GateToken] on a right answer.
class ServerParentGateScreen extends StatefulWidget {
  final ParentGateApi api;
  final DateTime Function() clock;

  const ServerParentGateScreen({
    super.key,
    required this.api,
    this.clock = DateTime.now,
  });

  @override
  State<ServerParentGateScreen> createState() => _ServerParentGateScreenState();
}

class _ServerParentGateScreenState extends State<ServerParentGateScreen> {
  final _controller = TextEditingController();
  GateChallenge? _challenge;
  String? _error;
  String? _blocked;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({String? error}) async {
    setState(() {
      _busy = true;
      _blocked = null;
      _error = error;
    });
    try {
      final challenge = await widget.api.challenge();
      if (!mounted) return;
      setState(() {
        _challenge = challenge;
        _busy = false;
      });
    } on GateError catch (e) {
      if (mounted) _fail(e);
    }
  }

  void _fail(GateError e) => setState(() {
    _busy = false;
    _blocked = switch (e.code) {
      'GATE_LOCKED' || 'RATE_LIMITED' =>
        'Coba lagi dalam ${((e.retryAfterSeconds ?? 900) / 60).ceil()} menit',
      'OFFLINE' => 'Perlu internet untuk memeriksa. Coba lagi.',
      _ => 'Tidak bisa memeriksa sekarang. Coba lagi.',
    };
  });

  Future<void> _submit() async {
    final challenge = _challenge;
    final answer = int.tryParse(_controller.text.trim());
    if (_busy || challenge == null || answer == null) return;
    setState(() => _busy = true);
    try {
      final token = await widget.api.verify(challenge.id, answer);
      if (mounted) Navigator.of(context).pop(token);
    } on GateError catch (e) {
      if (!mounted) return;
      _controller.clear();
      if (e.code == 'GATE_WRONG' && (e.attemptsLeft ?? 0) > 0) {
        setState(() {
          _busy = false;
          _error = 'Jawaban kurang tepat. Coba lagi.';
        });
      } else if (e.code == 'GATE_WRONG' || e.code == 'GATE_CHALLENGE_EXPIRED') {
        await _load(error: 'Jawaban kurang tepat. Coba lagi.');
      } else {
        _fail(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      appBar: AppBar(
        backgroundColor: AppColors.warmPage,
        elevation: 0,
        leading: BackButton(
          color: AppColors.deepBrown,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.family_restroom_rounded,
                  size: 56,
                  color: AppColors.ctaRust,
                ),
                const SizedBox(height: 20),
                Text(
                  'Verifikasi Orang Tua',
                  style: AppTextStyles.subheading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Bagian ini untuk Ayah atau Ibu. Selesaikan soal berikut untuk melanjutkan.',
                  style: AppTextStyles.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                if (blocked != null) ...[
                  Text(
                    blocked,
                    key: const ValueKey('gate-blocked'),
                    style: AppTextStyles.subheading,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _load,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(120, 48),
                    ),
                    child: const Text('Coba lagi'),
                  ),
                ] else ...[
                  Text(
                    _challenge == null ? '…' : '${_challenge!.question}  =  ?',
                    key: const ValueKey('gate-question'),
                    style: AppTextStyles.subheading.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('gate-answer'),
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    autofocus: true,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: 'Jawaban',
                      errorText: _error,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.ctaRust,
                        shape: const StadiumBorder(),
                        elevation: 0,
                      ),
                      child: Text('Lanjutkan', style: AppTextStyles.button),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
