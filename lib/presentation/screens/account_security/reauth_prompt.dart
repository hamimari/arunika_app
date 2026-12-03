import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/account_security/login_methods_cubit.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter/material.dart';

/// Asks the parent to sign in again before a sensitive action (PRD R7) and
/// returns a 5-minute re-auth token, or null when they back out.
///
/// Password users type their password (R7.2). Google-only users pick their
/// Google account again, which must be the linked one.
Future<String?> promptReauth(
  BuildContext context, {
  required bool hasPassword,
  required GoogleAuthRepository repository,
  required GoogleIdTokenProvider google,
}) async {
  if (hasPassword) {
    return showDialog<String>(
      context: context,
      builder: (_) => _PasswordReauthDialog(repository: repository),
    );
  }
  try {
    final idToken = await google.signIn();
    if (idToken == null) return null;
    return await repository.reauth(idToken: idToken);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loginMethodsErrorMessage(e))),
      );
    }
    return null;
  }
}

class _PasswordReauthDialog extends StatefulWidget {
  final GoogleAuthRepository repository;
  const _PasswordReauthDialog({required this.repository});

  @override
  State<_PasswordReauthDialog> createState() => _PasswordReauthDialogState();
}

class _PasswordReauthDialogState extends State<_PasswordReauthDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_controller.text.isEmpty) {
      setState(() => _error = 'Kata sandi tidak boleh kosong');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = await widget.repository.reauth(password: _controller.text);
      if (mounted) Navigator.of(context).pop(token);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = loginMethodsErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Konfirmasi kata sandi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Demi keamanan, masukkan kata sandi kamu dulu.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('reauth_password_field'),
            controller: _controller,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Kata sandi',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Lanjut'),
        ),
      ],
    );
  }
}

/// Asks for a new password (at least 8 characters). Returns it, or null.
Future<String?> promptNewPassword(BuildContext context, {required bool creating}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NewPasswordDialog(creating: creating),
  );
}

class _NewPasswordDialog extends StatefulWidget {
  final bool creating;
  const _NewPasswordDialog({required this.creating});

  @override
  State<_NewPasswordDialog> createState() => _NewPasswordDialogState();
}

class _NewPasswordDialogState extends State<_NewPasswordDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.length < 8) {
      setState(() => _error = 'Kata sandi minimal 8 karakter');
    } else if (_password.text.length > 72) {
      setState(() => _error = 'Kata sandi maksimal 72 karakter');
    } else if (_password.text != _confirm.text) {
      setState(() => _error = 'Kata sandi tidak sama');
    } else {
      Navigator.of(context).pop(_password.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.creating ? 'Buat kata sandi' : 'Ubah kata sandi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('new_password_field'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Kata sandi baru'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('confirm_password_field'),
            controller: _confirm,
            obscureText: true,
            decoration: InputDecoration(
              labelText: 'Ulangi kata sandi',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
