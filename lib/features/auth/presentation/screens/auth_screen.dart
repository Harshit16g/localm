import 'package:flutter/material.dart';
import 'package:localm/core/theme/app_tokens.dart';
import 'package:localm/shared/widgets/app_components.dart';
import '../widgets/auth_options_panel.dart';

/// Lightweight auth entry screen using static branding artwork instead of a
/// looping MP4 decoder, eliminating unnecessary decoder RAM and battery drain.
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.55),
            radius: 1.15,
            colors: [
              AppColors.emerald.withValues(alpha: 0.16),
              AppColors.amber.withValues(alpha: 0.06),
              AppColors.bgCanvas,
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                        vertical: AppSpacing.lg,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - AppSpacing.lg * 2).clamp(0, double.infinity),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(
                                  color: AppColors.emerald.withValues(alpha: 0.35),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.emerald.withValues(alpha: 0.18),
                                    blurRadius: 36,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: Image.asset(
                                  'assets/images/locallm-logo.png',
                                  width: 96,
                                  height: 96,
                                  cacheWidth: 288,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const Text(
                              'LocaLLM',
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: const Text(
                                'Offline-first AI for farmers, shopkeepers, students, and local communities.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  height: 1.45,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const Wrap(
                              alignment: WrapAlignment.center,
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                AppStatusPill(
                                  label: 'Offline Ready',
                                  color: AppColors.emerald,
                                  icon: Icons.offline_bolt_rounded,
                                ),
                                AppStatusPill(
                                  label: 'Cactus Edge',
                                  color: AppColors.amber,
                                  icon: Icons.memory_rounded,
                                ),
                                AppStatusPill(
                                  label: 'Cloud Sync',
                                  color: AppColors.info,
                                  icon: Icons.cloud_done_rounded,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const AuthOptionsPanel(),
            ],
          ),
        ),
      ),
    );
  }
}
