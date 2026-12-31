import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../bloc/posts_bloc.dart';
import '../bloc/states/posts_state.dart';
import '../bloc/events/posts_event.dart';
import '../../domain/entities/post.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: AppColors.bgCanvas,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/locallm-logo.png',
                width: 28,
                height: 28,
                cacheWidth: 84,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'LocaLLM Threads',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<PostsBloc>().add(LoadFeed());
        },
        color: AppColors.emerald,
        backgroundColor: AppColors.bgElevated,
        child: BlocBuilder<PostsBloc, PostsState>(
          builder: (context, state) {
            if (state is PostsLoading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.emerald),
              );
            } else if (state is PostsLoaded) {
              if (state.posts.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    AppEmptyState(
                      icon: Icons.feed_outlined,
                      title: 'No threads yet',
                      subtitle:
                          'Approve proposals inside Discussions to publish community advisories and updates here.',
                    ),
                  ],
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: state.posts.length,
                separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  return _buildPostCard(context, state.posts[index]);
                },
              );
            } else if (state is PostsError) {
              return AppEmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Could not load feed',
                subtitle: state.message,
                actionLabel: 'Retry',
                onAction: () => context.read<PostsBloc>().add(LoadFeed()),
              );
            }
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120),
                AppEmptyState(
                  icon: Icons.refresh_rounded,
                  title: 'Pull down to refresh',
                  subtitle: 'Load the latest community posts.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPostCard(BuildContext context, Post post) {
    final authorTag = post.authorId.length >= 6
        ? 'Member ${post.authorId.substring(0, 6)}'
        : 'Member ${post.authorId}';

    return AppSurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppModuleIconBadge(
                icon: Icons.person_rounded,
                color: AppColors.emerald,
                size: 38,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorTag,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      _formatTime(post.createdAt),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const AppStatusPill(
                label: 'Thread',
                color: AppColors.emerald,
                icon: Icons.public_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            post.content,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: AppColors.textSecondary,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _PostActionButton(icon: Icons.favorite_border_rounded, label: 'Like'),
              _PostActionButton(icon: Icons.chat_bubble_outline_rounded, label: 'Reply'),
              _PostActionButton(icon: Icons.share_outlined, label: 'Share'),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _PostActionButton extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PostActionButton({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      icon: Icon(icon, size: 19, color: AppColors.textMuted),
      constraints: const BoxConstraints(
        minWidth: AppSizes.touchTarget,
        minHeight: AppSizes.touchTarget,
      ),
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label action coming soon')),
        );
      },
    );
  }
}
