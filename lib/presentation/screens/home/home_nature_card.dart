import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/navigation/main_shell.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_tab.dart';
import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:flutter/material.dart';

/// Beranda's Tanya Alam card: an invitation to go outside and photograph
/// something.
///
/// It renders nothing for guests or while `tanya_alam` is off. It says nothing
/// about subscribing: a child without Akses Premium meets the locked preview
/// inside, which asks them to fetch a grown-up rather than showing a price.
class HomeNatureCard extends StatelessWidget {
  const HomeNatureCard({super.key});

  @override
  Widget build(BuildContext context) {
    final flags = locator<FeatureFlagsNotifier>();
    final auth = locator<AuthNotifier>();
    return ListenableBuilder(
      listenable: Listenable.merge([flags, auth]),
      builder: (context, _) {
        if (!flags.tanyaAlamEnabled || !auth.isLoggedIn) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Material(
            color: AppColors.categoryGreenBg,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              key: const ValueKey('home-tanya-alam'),
              borderRadius: BorderRadius.circular(22),
              onTap: () => MainShell.shellKey.currentState?.openBelajar(
                BelajarDestination.tanyaAlam,
              ),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.categoryGreen,
                      child: Icon(
                        Icons.local_florist_rounded,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tanya Alam',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Temukan sesuatu di luar, lalu foto untuk tahu '
                            'namanya.',
                            style: TextStyle(color: AppColors.textMedium),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
