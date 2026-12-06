import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_cubit.dart';
import 'package:arunika_app/presentation/screens/widgets/app_button.dart';
import 'package:arunika_app/presentation/screens/widgets/text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// "Masukkan kata sandi sekali lagi" (PRD R2.4): the Google email matches an
/// email account whose address was never proven, so its password is needed
/// once before Google is linked to it.
class LinkPasswordSheet extends StatefulWidget {
  const LinkPasswordSheet({super.key});

  @override
  State<LinkPasswordSheet> createState() => _LinkPasswordSheetState();
}

class _LinkPasswordSheetState extends State<LinkPasswordSheet> {
  String _password = '';
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GoogleSignInCubit, GoogleSignInState>(
      listenWhen: (p, c) => p.status != c.status,
      listener: (context, state) {
        // Pop only while this sheet is still the top route. After "Batal"
        // popped it, the exit animation keeps it mounted and the section's
        // dismiss() fires this listener again; a second pop would remove the
        // screen underneath (black screen).
        if (state.status != GoogleSignInStatus.needsPassword &&
            (ModalRoute.of(context)?.isCurrent ?? false)) {
          Navigator.of(context).pop();
        }
      },
      builder: (context, state) {
        final email = state.link?.emailMasked ?? '';
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hubungkan akun Google',
                  style: AppTextStyles.heading.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 8),
                Text(
                  'Email $email sudah terdaftar di arunika. Masukkan kata '
                  'sandi akun itu sekali saja untuk menghubungkannya dengan '
                  'Google.',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textMedium,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                AppTextField(
                  label: 'Kata Sandi',
                  hint: 'Kata sandi akun arunika',
                  obscure: _obscure,
                  error: state.linkError,
                  onChanged: (v) => _password = v,
                  suffix: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.primaryOrange,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                const SizedBox(height: 24),
                AppButton(
                  text: 'Hubungkan',
                  loading: state.isLinking,
                  onPressed: () => context
                      .read<GoogleSignInCubit>()
                      .linkWithPassword(_password),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
