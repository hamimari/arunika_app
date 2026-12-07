import 'package:arunika_app/features/peta_petualangan/data/pp_wipe.dart';
import 'package:arunika_app/features/report/data/report_cache.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/data/repositories/google_auth_repository.dart';
import 'package:arunika_app/presentation/screens/account_security/reauth_prompt.dart';
import 'package:arunika_app/services/google_id_token_provider.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/utils/price_format.dart';
import 'package:arunika_app/data/models/response/subscription_info.dart';
import 'package:arunika_app/data/repositories/user_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/widgets/active_subscription_view.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/features/momen/data/momen_wipe.dart';
import 'package:arunika_app/features/momen/drive/drive_auth.dart';
import 'package:arunika_app/features/momen/ui/momen_storage_screen.dart';
import 'package:arunika_app/presentation/screens/widgets/delete_account_dialog.dart';
import 'package:arunika_app/presentation/screens/profile/child_form.dart';
import 'package:arunika_app/presentation/screens/profile/profile_bloc.dart';
import 'package:arunika_app/presentation/screens/profile/profile_event.dart';
import 'package:arunika_app/presentation/screens/profile/profile_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:arunika_app/core/media/media_cache.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Set to true to open the edit sheet as soon as the profile is loaded —
  /// used by Tumbuh's "Lengkapi profil anak". Consumed once.
  static final ValueNotifier<bool> editRequested = ValueNotifier(false);

  void _openEditModal(BuildContext context) {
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
          child: _EditProfileSheet(profileBloc: profileBloc),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF5),
      body: SafeArea(
        child: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            final user = state.user;
            final child = user?.children.isNotEmpty == true
                ? user!.children.first
                : null;
            final ageText = child != null
                ? '${calculateAge(child.dateOfBirth)} Tahun'
                : '-';
            final parentName = user?.name ?? '-';

            return Column(
              children: [
                _EditRequestListener(onOpen: () => _openEditModal(context)),
                // ── Header — matches home page gradient style ──────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFFF4E6), Color(0xFFFFE0B2)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(28),
                      bottomRight: Radius.circular(28),
                    ),
                  ),
                  child: Row(
                    children: [
                      // Avatar
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.orange.shade200,
                        backgroundImage: child != null
                            ? MediaCache.image(
                                'https://api.dicebear.com/7.x/bottts/png?seed=${child.name}',
                              )
                            : null,
                        child: child == null
                            ? const Icon(
                                Icons.child_care,
                                color: Colors.white,
                                size: 28,
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      // Child name + age
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              child?.name ?? '-',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF6D4C41),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ageText,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF8D6E63),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Edit button
                      GestureDetector(
                        onTap: () => _openEditModal(context),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit_rounded,
                            color: Colors.orange,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Info cards ────────────────────────────────────────────
                Expanded(
                  child: RefreshIndicator(
                    color: Colors.orange,
                    onRefresh: () async =>
                        context.read<ProfileBloc>().add(ProfileInitial()),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        if (user?.isSubscribed == true &&
                            user?.subscription != null) ...[
                          _MembershipCard(subscription: user!.subscription!),
                          const SizedBox(height: 12),
                        ],
                        _InfoCard(
                          icon: Iconsax.user,
                          label: 'Orang Tua',
                          value: parentName,
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          icon: Iconsax.sms,
                          label: 'Email',
                          value: user?.emailAddress ?? '-',
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          icon: Iconsax.call,
                          label: 'Nomor Telepon',
                          value: user?.phoneNumber ?? '-',
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          icon: Iconsax.location,
                          label: 'Kota',
                          value: user?.city ?? '-',
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          icon: Iconsax.home,
                          label: 'Alamat',
                          value: user?.address ?? '-',
                        ),
                        const SizedBox(height: 12),
                        _InfoCard(
                          icon: Iconsax.receipt_2,
                          label: 'Transaksi',
                          value: 'Riwayat Pembayaran',
                          onTap: () => context.push('/payment-history'),
                        ),
                        // Momen Tumbuh: where photos live and the backups.
                        ListenableBuilder(
                          listenable: locator<FeatureFlagsNotifier>(),
                          builder: (context, _) {
                            if (!locator<FeatureFlagsNotifier>().momenEnabled) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: _InfoCard(
                                icon: Iconsax.gallery,
                                label: AppStrings.momenStorageRow,
                                value: 'Foto, cadangan, dan unduhan',
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const MomenStorageScreen(),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        // PRD R6: sign-in methods, behind google_login.
                        ListenableBuilder(
                          listenable: locator<FeatureFlagsNotifier>(),
                          builder: (context, _) {
                            if (!locator<FeatureFlagsNotifier>()
                                .googleLoginEnabled) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: _InfoCard(
                                icon: Iconsax.shield_tick,
                                label: 'Keamanan akun',
                                value: 'Cara masuk ke akun',
                                onTap: () => context.push('/account-security'),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 28),

                        // ── Logout ────────────────────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await locator<AuthNotifier>().logout();
                              if (context.mounted) context.go('/landing');
                            },
                            icon: const Icon(
                              Iconsax.logout,
                              color: Colors.orange,
                            ),
                            label: const Text(
                              'Keluar',
                              style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(
                                color: Colors.orange,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ── Delete account ──────────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _confirmDeleteAccount(context),
                            icon: const Icon(Iconsax.trash, color: Colors.red),
                            label: const Text(
                              'Hapus Akun',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(
                                color: Colors.red,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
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

  const _EditProfileSheet({required this.profileBloc});

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) =>
          prev.isSuccess != curr.isSuccess || prev.error != curr.error,
      listener: (context, state) {
        if (state.isSuccess == true) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profil berhasil diperbarui'),
              backgroundColor: Colors.green,
            ),
          );
        }
        if (state.error != null) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(state.error!),
                backgroundColor: Colors.red,
              ),
            );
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
                      const Expanded(
                        child: Text(
                          'Edit Profil',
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

// ── Membership card ───────────────────────────────────────────────────────────

class _MembershipCard extends StatelessWidget {
  final SubscriptionInfo subscription;

  const _MembershipCard({required this.subscription});

  @override
  Widget build(BuildContext context) {
    final daysLeft = subscription.daysLeft;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryOrange, AppColors.primaryOrangeDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subscription.planName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subscription.autoRenew && subscription.expiresAt != null
                ? 'Diperpanjang otomatis pada ${formatLongDate(subscription.expiresAt!)}'
                : daysLeft != null
                ? '$daysLeft hari lagi sebelum masa aktif berakhir'
                : 'Langganan aktif',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          // Nothing to pay for while the subscription is active — renewing is
          // offered only in its last days, and a Google Play subscription is
          // renewed in Google Play (the new period starts at the old expiry).
          if (subscription.canRenew) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => subscription.isGooglePlay
                    ? openPlaySubscription(subscription)
                    : context.push('/premium', extra: true),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Perpanjang',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Info card ──────────────────────────────────────────────────────────────────

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// When set, the card is tappable and shows a chevron.
  final VoidCallback? onTap;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.orange, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8D6E63),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6D4C41),
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Color(0xFF8D6E63),
            ),
        ],
      ),
    );
    if (onTap == null) return card;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}

// ── Helpers ────────────────────────────────────────────────────────────────────

int calculateAge(String dobString) {
  final dob = DateTime.parse(dobString);
  final now = DateTime.now();
  int age = now.year - dob.year;
  if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
    age--;
  }
  return age;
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
