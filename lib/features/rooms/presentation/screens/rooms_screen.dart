import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../bloc/rooms_bloc.dart';
import '../bloc/states/rooms_state.dart';
import '../bloc/events/rooms_event.dart';
import '../../domain/entities/room.dart';
import '../../domain/repositories/room_repository.dart';
import 'room_chat_screen.dart';
import '../bloc/room_chat_bloc.dart';

class RoomsScreen extends StatelessWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: AppColors.bgCanvas,
        title: const Text(
          'Rooms',
          style: TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'New room',
            icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.emerald),
            onPressed: () => _showCreateRoomDialog(context),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocBuilder<RoomsBloc, RoomsState>(
        builder: (context, state) {
          if (state is RoomsLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.emerald),
            );
          } else if (state is RoomsLoaded) {
            if (state.rooms.isEmpty) {
              return AppEmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'No rooms yet',
                subtitle: 'Start a personal chat, AI brainstorm room, or public thread.',
                actionLabel: 'New Room',
                onAction: () => _showCreateRoomDialog(context),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: state.rooms.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) => _buildRoomTile(context, state.rooms[index]),
            );
          } else if (state is RoomsError) {
            return AppEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load rooms',
              subtitle: state.message,
              actionLabel: 'Retry',
              onAction: () => context.read<RoomsBloc>().add(LoadMyRooms()),
            );
          }
          return AppEmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No rooms yet',
            actionLabel: 'New Room',
            onAction: () => _showCreateRoomDialog(context),
          );
        },
      ),
    );
  }

  Widget _buildRoomTile(BuildContext context, Room room) {
    final accent = _getRoomColor(room.type);
    final label = switch (room.type) {
      RoomType.private => 'Private',
      RoomType.ai => 'AI Room',
      RoomType.thread => 'Public Thread',
    };

    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BlocProvider(
              create: (_) => RoomChatBloc(
                RepositoryProvider.of<RoomRepository>(context),
              ),
              child: RoomChatScreen(room: room),
            ),
          ),
        );
      },
      child: Row(
        children: [
          AppModuleIconBadge(icon: _getRoomIcon(room.type), color: accent, size: 44),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.name ?? 'Untitled Room',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                AppStatusPill(label: label, color: accent),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }

  IconData _getRoomIcon(RoomType type) {
    switch (type) {
      case RoomType.private:
        return Icons.person_outline_rounded;
      case RoomType.ai:
        return Icons.auto_awesome_rounded;
      case RoomType.thread:
        return Icons.groups_rounded;
    }
  }

  Color _getRoomColor(RoomType type) {
    switch (type) {
      case RoomType.private:
        return AppColors.info;
      case RoomType.ai:
        return AppColors.amber;
      case RoomType.thread:
        return AppColors.emerald;
    }
  }

  void _showCreateRoomDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Create Room',
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCreateOption(
              title: 'Personal Chat',
              subtitle: 'Private 1-on-1 message room',
              icon: Icons.person_outline_rounded,
              color: AppColors.info,
              onTap: () {
                Navigator.pop(dialogContext);
                context.read<RoomsBloc>().add(const CreateRoomRequested(type: RoomType.private));
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _buildCreateOption(
              title: 'AI Collaboration',
              subtitle: 'Brainstorm with LocaLLM AI',
              icon: Icons.auto_awesome_rounded,
              color: AppColors.amber,
              onTap: () {
                Navigator.pop(dialogContext);
                context.read<RoomsBloc>().add(
                      const CreateRoomRequested(type: RoomType.ai, name: 'AI Brainstorm'),
                    );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _buildCreateOption(
              title: 'Public Thread',
              subtitle: 'Open community discussion',
              icon: Icons.groups_rounded,
              color: AppColors.emerald,
              onTap: () {
                Navigator.pop(dialogContext);
                context.read<RoomsBloc>().add(
                      const CreateRoomRequested(
                        type: RoomType.thread,
                        isPublic: true,
                        name: 'New Thread',
                      ),
                    );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppSurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.bgSurface,
      onTap: onTap,
      child: Row(
        children: [
          AppModuleIconBadge(icon: icon, color: color, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
