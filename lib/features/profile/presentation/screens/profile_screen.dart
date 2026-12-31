import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/guest_mode_service.dart';
import '../../../../core/services/ideas_service.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../ai/presentation/widgets/ai_settings_sheet.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/events/profile_event.dart';
import '../bloc/states/profile_state.dart';
import 'profile_edit_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<SavedIdea> _savedIdeas = [];

  @override
  void initState() {
    super.initState();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      context.read<ProfileBloc>().add(ProfileLoadRequested(userId));
    }
    _loadSavedIdeas();
  }

  Future<void> _loadSavedIdeas() async {
    final ideas = await IdeasService.getIdeas();
    if (mounted) {
      setState(() => _savedIdeas = ideas);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Profile',
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edge & Gateway Settings',
                          icon: const Icon(Icons.tune_rounded, color: AppColors.emerald),
                          onPressed: () => AiSettingsSheet.show(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Center(
                      child: AppModuleIconBadge(
                        icon: Icons.offline_bolt_rounded,
                        color: AppColors.emerald,
                        size: 76,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text(
                      'Guest Mode',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Center(
                      child: AppStatusPill(
                        label: 'Local AI & SQLite Active',
                        color: AppColors.emerald,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'Use all 6 AI modules, offline SQLite tools, and Cactus/GGUF models without signing in.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        color: AppColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            'AI Modules',
                            '${AppModuleMeta.all.length}',
                            AppColors.emerald,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _buildStatCard(
                            'Saved Ideas',
                            '${_savedIdeas.length}',
                            AppColors.amber,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton.icon(
                      onPressed: () => AiSettingsSheet.show(context),
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('Edge Models & Vercel Gateway'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: () => context.read<GuestModeService>().disableGuestMode(),
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('Sign In / Create Account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: BlocConsumer<ProfileBloc, ProfileState>(
          listener: (context, state) {
            if (state.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(backgroundColor: AppColors.error, content: Text(state.errorMessage!)),
              );
            }
          },
          builder: (context, state) {
            if (state.isLoading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              );
            }

            if (state.profile == null) {
              return AppEmptyState(
                icon: Icons.person_off_outlined,
                title: 'Profile unavailable',
                subtitle: 'Could not load your profile details right now.',
                actionLabel: 'Retry',
                onAction: () {
                  final userId = Supabase.instance.client.auth.currentUser?.id;
                  if (userId != null) {
                    context.read<ProfileBloc>().add(ProfileLoadRequested(userId));
                  }
                },
              );
            }

            final profile = state.profile!;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Profile',
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edge & Gateway Settings',
                            icon: const Icon(Icons.tune_rounded, color: AppColors.emerald),
                            onPressed: () => AiSettingsSheet.show(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Avatar + identity
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [AppColors.emerald, AppColors.amber],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 48,
                            backgroundColor: AppColors.bgElevated,
                            backgroundImage: profile.avatarUrl != null
                                ? NetworkImage(profile.avatarUrl!)
                                : null,
                            child: profile.avatarUrl == null
                                ? const Icon(Icons.person_rounded, size: 46, color: AppColors.textMuted)
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        profile.fullName ?? 'Member',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.email,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Honest live summary counters
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              'AI Modules',
                              '${AppModuleMeta.all.length}',
                              AppColors.emerald,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _buildStatCard(
                              'Saved Ideas',
                              '${_savedIdeas.length}',
                              AppColors.amber,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Bio
                      AppSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.info_outline_rounded, color: AppColors.emerald, size: 18),
                                SizedBox(width: AppSpacing.sm),
                                Text(
                                  'About',
                                  style: TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              (profile.bio != null && profile.bio!.trim().isNotEmpty)
                                  ? profile.bio!
                                  : 'Add your farming or local business focus to personalize your profile.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Phone
                      AppSurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        child: Row(
                          children: [
                            const AppModuleIconBadge(
                              icon: Icons.phone_outlined,
                              color: AppColors.info,
                              size: 40,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Phone Number',
                                    style: TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    profile.phoneNumber ?? 'Not provided',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Saved Ideas Ledger
                      Row(
                        children: [
                          const Icon(Icons.bookmark_rounded, color: AppColors.amber, size: 20),
                          const SizedBox(width: AppSpacing.sm),
                          const Expanded(
                            child: Text(
                              'Saved Ideas',
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Refresh saved ideas',
                            icon: const Icon(Icons.refresh_rounded, color: AppColors.textMuted),
                            onPressed: _loadSavedIdeas,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_savedIdeas.isEmpty)
                        const AppSurfaceCard(
                          child: AppEmptyState(
                            icon: Icons.bookmark_border_rounded,
                            title: 'No saved ideas yet',
                            subtitle: 'Long-press any message in Rooms to save it here.',
                          ),
                        )
                      else
                        ..._savedIdeas.map((idea) {
                          return AppSurfaceCard(
                            margin: const EdgeInsets.only(bottom: AppSpacing.md),
                            padding: EdgeInsets.zero,
                            child: ExpansionTile(
                              collapsedIconColor: AppColors.textMuted,
                              iconColor: AppColors.amber,
                              leading: const AppModuleIconBadge(
                                icon: Icons.lightbulb_outline_rounded,
                                color: AppColors.amber,
                                size: 36,
                              ),
                              title: Text(
                                idea.source,
                                style: const TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'Saved ${idea.savedAt.toIso8601String().split('T')[0]}',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        idea.content,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13.5,
                                          color: AppColors.textSecondary,
                                          height: 1.5,
                                        ),
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final messenger = ScaffoldMessenger.of(context);
                                            await IdeasService.deleteIdea(idea.id);
                                            await _loadSavedIdeas();
                                            messenger.showSnackBar(
                                              const SnackBar(content: Text('Idea removed')),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 16,
                                            color: AppColors.error,
                                          ),
                                          label: const Text(
                                            'Delete',
                                            style: TextStyle(color: AppColors.error),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      const SizedBox(height: AppSpacing.xl),

                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileEditScreen(profile: profile),
                            ),
                          );
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit Profile'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () => AiSettingsSheet.show(context),
                        icon: const Icon(Icons.memory_rounded, size: 18, color: AppColors.emerald),
                        label: const Text('Edge Models & Vercel Gateway'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (dialogCtx) => AlertDialog(
                              title: const Text(
                                'Log out',
                                style: TextStyle(fontFamily: 'Outfit', color: AppColors.textPrimary),
                              ),
                              content: const Text(
                                'Are you sure you want to end this session?',
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogCtx),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    context.read<ProfileBloc>().add(ProfileLogoutRequested());
                                    Navigator.pop(dialogCtx);
                                  },
                                  child: const Text(
                                    'Log out',
                                    style: TextStyle(color: AppColors.error),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: BorderSide(color: AppColors.error.withValues(alpha: 0.6)),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Log out'),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String count, Color color) {
    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Column(
        children: [
          Text(
            count,
            style: TextStyle(
              color: color,
              fontFamily: 'Outfit',
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontFamily: 'Inter',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
