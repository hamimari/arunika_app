import 'package:arunika_app/features/peta_petualangan/data/pp_wipe.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/features/momen/data/momen_wipe.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/ui/momen_storage_screen.dart';
import 'package:arunika_app/features/report/data/report_cache.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/account_security/reauth_prompt.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/utils/price_format.dart';
import 'package:arunika_app/data/models/response/user_response.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/widgets/active_subscription_view.dart';
import 'package:arunika_app/presentation/screens/widgets/delete_account_dialog.dart';
import 'package:arunika_app/presentation/screens/profile/child_form.dart';
import 'package:arunika_app/presentation/screens/profile/profile_bloc.dart';
import 'package:arunika_app/presentation/screens/profile/profile_event.dart';
import 'package:arunika_app/presentation/screens/profile/profile_state.dart';
import 'package:arunika_app/presentation/screens/profile/profile_widgets.dart';
import 'package:arunika_app/presentation/widgets/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Set to true to open the edit sheet as soon as the profile is loaded —
  /// used by Tumbuh's "Lengkapi profil anak". Consumed once.
  static final ValueNotifier<bool> editRequested = ValueNotifier(false);

  /// The pencil edits the parent, "Kelola" the children.
  void _openEditModal(BuildContext context, ProfileEditMode mode) {
    final profileBloc = context.read<ProfileBloc>();
    final child = profileBloc.state.user?.children.isNotEmpty == true
        ? profileBloc.state.user!.children.first
        : null;

    if (child == null) return;

    profileBloc.add(
      ChildPrefilled(
        name: child.name,
        gender: child.gender,
        birthDate: DateTime.parse(child.dateOfBirth),
      ),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (_) {
        return BlocProvider.value(
          value: profileBloc,
          child: _EditProfileSheet(profileBloc: profileBloc, mode: mode),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBF6F0),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFDEBDD), Color(0xFFFBF6F0)],
            stops: [0, 0.3],
          ),
        ),
        child: SafeArea(
          child: BlocBuilder<ProfileBloc, ProfileState>(
            builder: (context, state) {
              final user = state.user;
              final children = user?.children ?? const [];

              return RefreshIndicator(
                color: profileAccent,
                onRefresh: () async =>
                    context.read<ProfileBloc>().add(ProfileInitial()),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    _EditRequestListener(
                      onOpen: () =>
                          _openEditModal(context, ProfileEditMode.child),
                    ),
                    ProfileHeader(
                      name: user?.name ?? '-',
                      email: user?.emailAddress ?? '',
                      onEdit: () =>
                          _openEditModal(context, ProfileEditMode.parent),
                    ),
                    const SizedBox(height: 16),
                    FamilyCard(
                      children: children,
                      onManage: () =>
                          _openEditModal(context, ProfileEditMode.child),
                    ),
                    const SizedBox(height: 16),
                    _premium(context, user),
                    const SizedBox(height: 16),
                    const ProfileSectionLabel('Akun'),
                    _account(context),
                    const SizedBox(height: 20),
                    _logoutButton(context),
                    const SizedBox(height: 8),
                    _deleteAccount(context),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// A subscriber sees the plan; everyone else is invited to look at Premium.
  Widget _premium(BuildContext context, UserResponse? user) {
    final subscription = user?.isSubscribed == true ? user?.subscription : null;
    if (subscription == null) {
      return PremiumCard(
        planName: null,
        message: 'Belum aktif. Satu langganan untuk seluruh keluarga.',
        action: 'Lihat Akses Premium',
        onAction: () => context.push('/premium'),
      );
    }
    final daysLeft = subscription.daysLeft;
    // Nothing to pay for while the subscription is active: renewing is
    // offered only in its last days, and a Google Play subscription is
    // renewed in Google Play (the new period starts at the old expiry).
    return PremiumCard(
      planName: subscription.planName,
      message: subscription.autoRenew && subscription.expiresAt != null
          ? 'Diperpanjang otomatis pada ${formatLongDate(subscription.expiresAt!)}'
          : daysLeft != null
          ? '$daysLeft hari lagi sebelum masa aktif berakhir'
          : 'Langganan aktif',
      action: subscription.canRenew ? 'Perpanjang' : null,
      onAction: () => subscription.isGooglePlay
          ? openPlaySubscription(subscription)
          : context.push('/premium', extra: true),
    );
  }

  Widget _account(BuildContext context) {
    return ListenableBuilder(
      listenable: locator<FeatureFlagsNotifier>(),
      builder: (context, _) => ProfileRows(
        rows: [
          // Momen Tumbuh: where photos live and the backups.
          if (locator<FeatureFlagsNotifier>().momenEnabled)
            ProfileRow(
              icon: Iconsax.gallery,
              tint: RowTint.peach,
              title: AppStrings.momenStorageRow,
              subtitle: 'Foto, cadangan, dan unduhan',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MomenStorageScreen(),
                ),
              ),
            ),
          // PRD R6: sign-in methods, behind google_login.
          if (locator<FeatureFlagsNotifier>().googleLoginEnabled)
            ProfileRow(
              icon: Iconsax.shield_tick,
              tint: RowTint.peach,
              title: 'Keamanan akun',
              subtitle: 'Cara masuk ke akun',
              onTap: () => context.push('/account-security'),
            ),
          ProfileRow(
            icon: Iconsax.receipt_2,
            tint: RowTint.blue,
            title: 'Riwayat pembayaran',
            subtitle: 'Langganan dan pembelian',
            onTap: () => context.push('/payment-history'),
          ),
        ],
      ),
    );
  }

  Widget _logoutButton(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 56,
        minWidth: double.infinity,
      ),
      child: OutlinedButton.icon(
        onPressed: () async {
          await locator<AuthNotifier>().logout();
          if (context.mounted) context.go('/landing');
        },
        icon: const Icon(Iconsax.logout, size: 20, color: Color(0xFF231F1C)),
        label: Text('Keluar', style: profileText(16, weight: FontWeight.w700)),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          side: const BorderSide(color: Color(0xFFEADFD3), width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  Widget _deleteAccount(BuildContext context) {
    const red = Color(0xFFB3261E);
    return Column(
      children: [
        TextButton.icon(
          onPressed: () => _confirmDeleteAccount(context),
          icon: const Icon(Iconsax.trash, size: 18, color: red),
          label: Text(
            'Hapus akun',
            style: profileText(15, weight: FontWeight.w600, color: red),
          ),
          style: TextButton.styleFrom(minimumSize: const Size(44, 48)),
        ),
        Text(
          'Semua data keluarga ikut dihapus permanen.',
          textAlign: TextAlign.center,
          style: profileText(12.5, color: const Color(0xFF6B6158)),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final driveNote =
        locator<FeatureFlagsNotifier>().momenEnabled &&
            await locator<DriveAuth>().isConnected()
        ? AppStrings.momenDeleteDriveNote
        : null;
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteAccountDialog(extraNote: driveNote),
    );
    if (confirmed != true || !context.mounted) return;

    // PRD R7.1: while google_login is on, deleting needs a fresh sign-in.
    String? reauthToken;
    if (locator<FeatureFlagsNotifier>().googleLoginEnabled) {
      final repo = locator<GoogleAuthRepository>();
      bool hasPassword = true;
      try {
        final methods = await repo.loginMethods();
        hasPassword = methods.any((m) => m.provider == LoginProvider.password);
      } catch (_) {}
      if (!context.mounted) return;
      reauthToken = await promptReauth(
        context,
        hasPassword: hasPassword,
        repository: repo,
        google: locator<GoogleIdTokenProvider>(),
      );
      if (reauthToken == null || !context.mounted) return;
    }

    try {
      await locator<UserRepository>().deleteAccount(reauthToken: reauthToken);
      if (locator.isRegistered<BhRepository>()) {
        await locator<BhRepository>().wipe();
        await wipeReportData();
      }
      await wipeMomenData();
      await wipePpData();
      await locator<AuthNotifier>().logout();
      if (context.mounted) context.go('/landing');
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menghapus akun. Silakan coba lagi.'),
          ),
        );
      }
    }
  }
}

// ── Edit profile bottom sheet ──────────────────────────────────────────────────

class _EditProfileSheet extends StatelessWidget {
  final ProfileBloc profileBloc;
  final ProfileEditMode mode;

  const _EditProfileSheet({required this.profileBloc, required this.mode});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) =>
          prev.isSuccess != curr.isSuccess || prev.error != curr.error,
      listener: (context, state) {
        if (state.isSuccess == true) {
          Navigator.pop(context);
          showAppToast(context, 'Profil berhasil diperbarui');
        }
        if (state.error != null) {
          Navigator.pop(context);
          showAppToast(context, state.error!, kind: ToastKind.error);
        }
      },
      child: SafeArea(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Drag handle ───────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),

                // ── Sheet header ──────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          mode == ProfileEditMode.parent
                              ? 'Ubah data orang tua'
                              : 'Kelola anak',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6D4C41),
                          ),
                        ),
                      ),
                      // ── Close / cancel button ─────────────────────────
                      TextButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.orange,
                        ),
                        label: const Text(
                          'Batal',
                          style: TextStyle(color: Colors.orange),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1),

                // ── Scrollable form ───────────────────────────────────────
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: ChildForm(
                      mode: mode,
                      onSubmit: () {
                        context.read<ProfileBloc>().add(EditSubmitted());
                      },
                    ),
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

/// Opens the edit sheet when [ProfileScreen.editRequested] is set, waiting
/// for the profile to load first. Renders nothing.
class _EditRequestListener extends StatefulWidget {
  final VoidCallback onOpen;

  const _EditRequestListener({required this.onOpen});

  @override
  State<_EditRequestListener> createState() => _EditRequestListenerState();
}

class _EditRequestListenerState extends State<_EditRequestListener> {
  @override
  void initState() {
    super.initState();
    ProfileScreen.editRequested.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didUpdateWidget(_EditRequestListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Rebuilt when the profile state changes, e.g. once it has loaded.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    ProfileScreen.editRequested.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (!mounted || !ProfileScreen.editRequested.value) return;
    if (context.read<ProfileBloc>().state.user?.children.isNotEmpty != true) {
      return;
    }
    ProfileScreen.editRequested.value = false;
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
