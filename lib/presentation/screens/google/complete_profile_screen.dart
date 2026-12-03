import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/google/complete_signup_cubit.dart';
import 'package:arunika_app/presentation/screens/google/google_sign_in_section.dart';
import 'package:arunika_app/presentation/screens/widgets/app_button.dart';
import 'package:arunika_app/presentation/screens/widgets/consent_checkboxes.dart';
import 'package:arunika_app/presentation/screens/widgets/date_field.dart';
import 'package:arunika_app/presentation/screens/widgets/dropdown_field.dart';
import 'package:arunika_app/presentation/screens/widgets/error_dialog.dart';
import 'package:arunika_app/presentation/screens/widgets/text_field.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Lengkapi profil (PRD R3) for a new Google user.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  late final TextEditingController _fullName;
  final _birthDate = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fullName = TextEditingController(
      text: context.read<CompleteSignupCubit>().state.fullName,
    );
  }

  @override
  void dispose() {
    _fullName.dispose();
    _birthDate.dispose();
    super.dispose();
  }

  Future<void> _changeAccount() async {
    // "Ganti": forget this Google account so the picker shows again.
    await locator<GoogleIdTokenProvider>().signOut();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.read<CompleteSignupCubit>().profile;
    return BlocListener<CompleteSignupCubit, CompleteSignupState>(
      listenWhen: (p, c) =>
          p.isSuccess != c.isSuccess || (c.error != null && p.error != c.error),
      listener: (context, state) async {
        if (state.isSuccess) {
          context.go('/shell');
          return;
        }
        if (state.error != null) {
          await showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => AppErrorSheet(
              title: 'Yah, ada kendala',
              message: state.error!,
              onConfirm: () {},
            ),
          );
          if (state.expired && context.mounted) context.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.creamBackground,
        appBar: AppBar(
          backgroundColor: AppColors.creamBackground,
          elevation: 0,
          foregroundColor: AppColors.textDark,
          title: Text('Lengkapi profil', style: AppTextStyles.subheading),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _GoogleAccountCard(
                  name: profile.name,
                  email: profile.email,
                  onChange: _changeAccount,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: BlocBuilder<CompleteSignupCubit, CompleteSignupState>(
                    builder: (context, state) {
                      final cubit = context.read<CompleteSignupCubit>();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppTextField(
                            controller: _fullName,
                            label: 'Nama lengkap',
                            hint: 'Nama kamu',
                            error: state.fullNameError,
                            onChanged: cubit.fullNameChanged,
                          ),
                          const SizedBox(height: 20),
                          Text('Data anak', style: AppTextStyles.subheading),
                          const SizedBox(height: 12),
                          AppTextField(
                            label: 'Nama Anak',
                            hint: 'Contoh: Dinda',
                            error: state.childNameError,
                            onChanged: cubit.childNameChanged,
                          ),
                          const SizedBox(height: 12),
                          AppDateField(
                            controller: _birthDate,
                            label: 'Tanggal Lahir Anak',
                            value: state.childBirthDate,
                            hint: '22/11/2022',
                            error: state.childBirthDateError,
                            onChanged: cubit.childBirthDateChanged,
                          ),
                          const SizedBox(height: 12),
                          AppDropdownField(
                            label: 'Jenis Kelamin',
                            value: state.childGender,
                            hint: 'Pilih Jenis Kelamin',
                            error: state.childGenderError,
                            items: const [
                              DropdownMenuItem(
                                value: 'Laki-Laki',
                                child: Text('Laki-Laki'),
                              ),
                              DropdownMenuItem(
                                value: 'Perempuan',
                                child: Text('Perempuan'),
                              ),
                            ],
                            onChanged: cubit.childGenderChanged,
                          ),
                          const SizedBox(height: 16),
                          ConsentCheckboxes(
                            termsAccepted: state.termsAccepted,
                            parentalAccepted: state.parentalAccepted,
                            onTermsChanged: cubit.termsToggled,
                            onParentalChanged: cubit.parentalToggled,
                          ),
                          const SizedBox(height: 24),
                          AppButton(
                            key: const Key('complete_signup_button'),
                            text: 'Mulai pakai arunika',
                            enabled: state.consentGiven,
                            loading: state.isSubmitting,
                            onPressed: cubit.submit,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleAccountCard extends StatelessWidget {
  final String name;
  final String email;
  final VoidCallback onChange;

  const _GoogleAccountCard({
    required this.name,
    required this.email,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CustomPaint(painter: GoogleLogoPainter()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? email : name,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  email,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMedium,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(onPressed: onChange, child: const Text('Ganti')),
        ],
      ),
    );
  }
}
