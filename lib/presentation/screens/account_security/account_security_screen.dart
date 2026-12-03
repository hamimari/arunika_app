import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/account_security/login_methods_cubit.dart';
import 'package:arunika_app/presentation/screens/account_security/reauth_prompt.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Profil › Keamanan akun (PRD R6): Email & password (Ubah / Buat password)
/// and Google (Hubungkan / Lepas). The last method can't be removed.
class AccountSecurityScreen extends StatelessWidget {
  /// Hides "Hubungkan" (tests and builds without Google).
  final bool Function() canLinkGoogle;

  const AccountSecurityScreen({
    super.key,
    this.canLinkGoogle = googleSignInAvailable,
  });

  Future<String?> _reauth(BuildContext context) {
    final cubit = context.read<LoginMethodsCubit>();
    return promptReauth(
      context,
      hasPassword: cubit.state.hasPassword,
      repository: cubit.repository,
      google: cubit.google,
    );
  }

  Future<void> _changePassword(BuildContext context) async {
    final cubit = context.read<LoginMethodsCubit>();
    final creating = !cubit.state.hasPassword;
    String? token;
    if (!creating) {
      token = await _reauth(context);
      if (token == null || !context.mounted) return;
    }
    final password = await promptNewPassword(context, creating: creating);
    if (password == null) return;
    await cubit.setPassword(password, reauthToken: token);
  }

  Future<void> _unlinkGoogle(BuildContext context) async {
    final cubit = context.read<LoginMethodsCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Lepas akun Google?'),
        content: const Text(
          'Kamu tidak bisa lagi masuk dengan akun Google ini. '
          'Masuk tetap bisa dengan email dan kata sandi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Lepas'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final token = await _reauth(context);
    if (token == null) return;
    await cubit.unlink(LoginProvider.google, token);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LoginMethodsCubit, LoginMethodsState>(
      listenWhen: (p, c) =>
          (c.message != null && c.message != p.message) ||
          (c.error != null && c.error != p.error),
      listener: (context, state) {
        final text = state.message ?? state.error;
        if (text != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(text)),
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.creamBackground,
        appBar: AppBar(
          backgroundColor: AppColors.creamBackground,
          elevation: 0,
          foregroundColor: AppColors.textDark,
          title: Text('Keamanan akun', style: AppTextStyles.subheading),
        ),
        body: BlocBuilder<LoginMethodsCubit, LoginMethodsState>(
          builder: (context, state) {
            if (state.isLoading && state.methods.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            final password = state.method(LoginProvider.password);
            final google = state.method(LoginProvider.google);
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Cara masuk ke akun arunika kamu.',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textMedium,
                  ),
                ),
                const SizedBox(height: 16),
                _MethodCard(
                  icon: const Icon(Icons.mail_outline, color: AppColors.textDark),
                  title: 'Email & kata sandi',
                  subtitle: password?.email ?? 'Belum ada kata sandi',
                  action: TextButton(
                    key: const Key('password_action'),
                    onPressed: state.isBusy
                        ? null
                        : () => _changePassword(context),
                    child: Text(password == null ? 'Buat password' : 'Ubah'),
                  ),
                ),
                const SizedBox(height: 12),
                _MethodCard(
                  icon: const SizedBox(
                    width: 22,
                    height: 22,
                    child: CustomPaint(painter: GoogleLogoPainter()),
                  ),
                  title: 'Google',
                  subtitle: google?.email ?? 'Belum terhubung',
                  note: google != null && !google.removable
                      ? 'Ini satu-satunya cara masuk ke akunmu. Buat password '
                            'dulu sebelum melepas Google.'
                      : null,
                  action: google != null
                      ? TextButton(
                          key: const Key('google_action'),
                          onPressed: state.isBusy || !google.removable
                              ? null
                              : () => _unlinkGoogle(context),
                          child: const Text('Lepas'),
                        )
                      : canLinkGoogle()
                      ? TextButton(
                          key: const Key('google_action'),
                          onPressed: state.isBusy
                              ? null
                              : () => context
                                    .read<LoginMethodsCubit>()
                                    .linkGoogle(),
                          child: const Text('Hubungkan'),
                        )
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  'Setiap perubahan kami beri tahu lewat email.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final String? note;
  final Widget? action;

  const _MethodCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.note,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              icon,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMedium,
                      ),
                    ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(
              note!,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
