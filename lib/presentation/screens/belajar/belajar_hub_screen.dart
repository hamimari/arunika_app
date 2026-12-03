import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/constants/app_strings.dart';
import 'package:arunika_app/constants/app_text_styles.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/core/media/media_cache.dart';
import 'package:arunika_app/data/repositories/category_repository.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/angka/angka_widgets.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_tab.dart';
import 'package:arunika_app/presentation/screens/huruf/huruf_widgets.dart';
import 'package:arunika_app/presentation/screens/widgets/login_required_dialog.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

/// "Belajar — Pilih petualangan belajar hari ini!": one card per learning
/// feature. Stimulasi Bayi joins here when it ships.
///
/// Each card is turned on or off by its feature flag; its name, subtitle and
/// icon image come from the Belajar menu set in the backoffice
/// ([CategoryRepository]), falling back to the built-in ones.
class BelajarHubScreen extends StatefulWidget {
  final ValueChanged<BelajarDestination> onOpen;

  const BelajarHubScreen({super.key, required this.onOpen});

  /// Loads a card's icon image. Swappable in tests.
  @visibleForTesting
  static ImageProvider Function(String url) imageProvider = MediaCache.image;

  @override
  State<BelajarHubScreen> createState() => _BelajarHubScreenState();
}

class _BelajarHubScreenState extends State<BelajarHubScreen> {
  @override
  void initState() {
    super.initState();
    locator<CategoryRepository>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final onOpen = widget.onOpen;
    return Scaffold(
      backgroundColor: AppColors.warmPage,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            Text(AppStrings.navBelajar, style: AppTextStyles.displayLarge),
            const SizedBox(height: 2),
            Text(
              AppStrings.belajarSubtitle,
              style: AppTextStyles.body.copyWith(color: AppColors.textMedium),
            ),
            const SizedBox(height: 6),
            _MenuCard(
              menuKey: BelajarMenuKey.kartuAr,
              enabled: (f) => f.belajarKartuArEnabled,
              title: AppStrings.navCollection,
              description: 'Lihat hewan jadi nyata lewat kamera',
              action: 'Buka',
              background: const Color(0xFFFDE7D6),
              accent: AppColors.ctaRust,
              icon: Iconsax.box_1,
              onTap: (_) => onOpen(BelajarDestination.kartuAr),
            ),
            _MenuCard(
              menuKey: BelajarMenuKey.dongeng,
              enabled: (f) => f.belajarDongengEnabled,
              title: AppStrings.navDongeng,
              description: 'Cerita seru penuh pesan baik',
              action: 'Buka',
              background: const Color(0xFFEDE8F8),
              accent: const Color(0xFF6A4FB3),
              icon: Iconsax.book_1,
              onTap: (_) => onOpen(BelajarDestination.dongeng),
            ),
            _AngkaCard(onOpen: () => onOpen(BelajarDestination.angka)),
            _HurufCard(onOpen: () => onOpen(BelajarDestination.huruf)),
            _TanyaAlamCard(onOpen: () => onOpen(BelajarDestination.tanyaAlam)),
          ],
        ),
      ),
    );
  }
}

/// A Belajar card shown when [enabled] says its flag is on, with its title,
/// subtitle and image from the Belajar menu row for [menuKey] when one is set.
class _MenuCard extends StatelessWidget {
  final String menuKey;
  final bool Function(FeatureFlagsNotifier flags) enabled;
  final String title;
  final String description;
  final String action;
  final Color background;
  final Color accent;
  final IconData icon;
  final void Function(BuildContext context) onTap;

  const _MenuCard({
    required this.menuKey,
    required this.enabled,
    required this.title,
    required this.description,
    required this.action,
    required this.background,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final flags = locator<FeatureFlagsNotifier>();
    final menu = locator<CategoryRepository>();
    return ListenableBuilder(
      listenable: Listenable.merge([flags, menu]),
      builder: (context, _) {
        if (!enabled(flags)) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _BelajarCard(
            key: ValueKey('belajar-$menuKey-card'),
            title: menu.nameFor(menuKey) ?? title,
            description: menu.descriptionFor(menuKey) ?? description,
            action: action,
            background: background,
            accent: accent,
            icon: icon,
            imageUrl: menu.imageFor(menuKey),
            onTap: () => onTap(context),
          ),
        );
      },
    );
  }
}

/// Belajar Angka: shown when `belajar_angka` is on. Guests are asked to sign
/// in first, since progress belongs to a child.
class _AngkaCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _AngkaCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return _MenuCard(
      menuKey: BelajarMenuKey.angka,
      enabled: (f) => f.belajarAngkaEnabled,
      title: AppStrings.angkaCardTitle,
      description: AppStrings.angkaCardDescription,
      action: AppStrings.angkaCardAction,
      background: AngkaColors.sky,
      accent: AngkaColors.blue,
      icon: Icons.numbers_rounded,
      onTap: (context) {
        if (!locator<AuthNotifier>().isLoggedIn) {
          showLoginRequiredDialog(context, featureLabel: AppStrings.angkaTitle);
          return;
        }
        onOpen();
      },
    );
  }
}

/// Belajar Huruf: shown when `belajar_huruf` is on. Guests are asked to sign
/// in first, since progress belongs to a child.
class _HurufCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _HurufCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return _MenuCard(
      menuKey: BelajarMenuKey.huruf,
      enabled: (f) => f.belajarHurufEnabled,
      title: AppStrings.hurufCardTitle,
      description: AppStrings.hurufCardDescription,
      action: 'Buka',
      background: HurufColors.mint,
      accent: HurufColors.teal,
      icon: Icons.abc_rounded,
      onTap: (context) {
        if (!locator<AuthNotifier>().isLoggedIn) {
          showLoginRequiredDialog(context, featureLabel: AppStrings.hurufTitle);
          return;
        }
        onOpen();
      },
    );
  }
}

/// Tanya Alam: shown when `tanya_alam` is on. Guests sign in first, because
/// the quota and the journal belong to a child. Nothing here says anything
/// about buying: a child without Akses Premium meets the locked preview, which
/// asks them to fetch a grown-up.
class _TanyaAlamCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _TanyaAlamCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return _MenuCard(
      menuKey: BelajarMenuKey.tanyaAlam,
      enabled: (f) => f.tanyaAlamEnabled,
      title: 'Tanya Alam',
      description: 'Foto tumbuhan atau hewan, Arunika yang cerita',
      action: 'Buka',
      background: const Color(0xFFE8F8EA),
      accent: AppColors.categoryGreen,
      icon: Icons.local_florist_rounded,
      onTap: (context) {
        if (!locator<AuthNotifier>().isLoggedIn) {
          showLoginRequiredDialog(context, featureLabel: 'Tanya Alam');
          return;
        }
        onOpen();
      },
    );
  }
}

class _BelajarCard extends StatelessWidget {
  final String title;
  final String description;
  final String action;
  final Color background;
  final Color accent;
  final IconData icon;
  final String? imageUrl;
  final VoidCallback onTap;

  const _BelajarCard({
    super.key,
    required this.title,
    required this.description,
    required this.action,
    required this.background,
    required this.accent,
    required this.icon,
    this.imageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title. $description',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.heading.copyWith(fontSize: 20),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textDark.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            action,
                            style: AppTextStyles.button.copyWith(
                              color: accent,
                              fontSize: 15,
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: accent),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _tileContent(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The menu image when set, else the built-in icon — also while the image
  /// loads and when it fails.
  Widget _tileContent() {
    final fallback = Icon(icon, color: accent, size: 40);
    final url = imageUrl;
    if (url == null) return fallback;
    return Image(
      key: const ValueKey('belajar-card-image'),
      image: BelajarHubScreen.imageProvider(url),
      fit: BoxFit.contain,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          wasSynchronouslyLoaded || frame != null ? child : fallback,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
