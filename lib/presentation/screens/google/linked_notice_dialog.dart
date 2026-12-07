import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/auth/session_starter.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_section.dart';
import 'package:flutter/material.dart';

/// Shows "Akun Google kamu sudah terhubung" once after Google was linked to
/// an existing account (PRD R2.3). [pending] is injectable for tests.
Future<void> showLinkedNoticeIfPending(
  BuildContext context, {
  Future<bool> Function() pending = LinkedNotice.consume,
}) async {
  if (!await pending() || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const SizedBox(
        width: 36,
        height: 36,
        child: CustomPaint(painter: GoogleLogoPainter()),
      ),
      title: Text(
        'Akun Google kamu sudah terhubung',
        textAlign: TextAlign.center,
        style: AppTextStyles.subheading,
      ),
      content: const Text(
        'Mulai sekarang kamu bisa masuk dengan Google. Data keluarga dan '
        'anak kamu tetap sama, dan kata sandi lama masih bisa dipakai.',
        textAlign: TextAlign.center,
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Oke'),
        ),
      ],
    ),
  );
}
