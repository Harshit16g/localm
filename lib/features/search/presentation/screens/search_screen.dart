import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../rooms/domain/repositories/room_repository.dart';
import '../../../rooms/presentation/screens/room_chat_screen.dart';
import '../../../rooms/presentation/bloc/room_chat_bloc.dart';
import '../../../rooms/domain/entities/room.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final SupabaseClient _client = Supabase.instance.client;

  late TabController _tabController;
  bool _isLoading = false;
  List<Map<String, dynamic>> _userResults = [];
  List<Map<String, dynamic>> _postResults = [];
  String _activeQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
        if (_searchController.text.trim().isNotEmpty) {
          _performSearch(_searchController.text.trim());
        }
      }
    });
    _loadPopularItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPopularItems() async {
    setState(() {
      _isLoading = true;
      _activeQuery = '';
    });
    try {
      final currentUserId = _client.auth.currentUser?.id;
      var usersQuery = _client.from('profiles').select();
      if (currentUserId != null) {
        usersQuery = usersQuery.neq('id', currentUserId);
      }
      final usersData = await usersQuery.limit(10);
      final postsData = await _client.from('rooms').select().eq('is_public', true).limit(10);

      if (mounted) {
        setState(() {
          _userResults = List<Map<String, dynamic>>.from(usersData as List);
          _postResults = List<Map<String, dynamic>>.from(postsData as List);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[LocaLLM/Search] Load initial error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _performSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _loadPopularItems();
      return;
    }

    setState(() {
      _isLoading = true;
      _activeQuery = trimmed;
    });

    try {
      final currentUserId = _client.auth.currentUser?.id;
      if (_tabController.index == 0) {
        final data = await _client
            .from('rooms')
            .select()
            .eq('is_public', true)
            .ilike('name', '%$trimmed%')
            .limit(20);
        if (mounted) {
          setState(() {
            _postResults = List<Map<String, dynamic>>.from(data as List);
            _isLoading = false;
          });
        }
      } else {
        var userQuery = _client
            .from('profiles')
            .select()
            .or('full_name.ilike.%$trimmed%,email.ilike.%$trimmed%');
        if (currentUserId != null) {
          userQuery = userQuery.neq('id', currentUserId);
        }
        final data = await userQuery.limit(20);
        if (mounted) {
          setState(() {
            _userResults = List<Map<String, dynamic>>.from(data as List);
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('[LocaLLM/Search] Query error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _initiateChat(BuildContext context, String targetUserId, String targetUserName) async {
    setState(() => _isLoading = true);
    final roomRepo = RepositoryProvider.of<RoomRepository>(context);
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      final room = await roomRepo.createPrivateChat(targetUserId, targetUserName);
      if (!mounted) return;
      setState(() => _isLoading = false);
      navigator.push(
        MaterialPageRoute(
          builder: (_) => BlocProvider(
            create: (_) => RoomChatBloc(roomRepo),
            child: RoomChatScreen(room: room),
          ),
        ),
      );
    } catch (e) {
      debugPrint('[LocaLLM/Search] Create chat failed: $e');
      if (mounted) setState(() => _isLoading = false);
      scaffoldMessenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Failed to start chat: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.md),
              child: Text(
                'Discover',
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                controller: _searchController,
                onChanged: _performSearch,
                style: const TextStyle(color: AppColors.textPrimary, fontFamily: 'Inter'),
                decoration: InputDecoration(
                  hintText: _tabController.index == 0
                      ? 'Search public threads...'
                      : 'Search people by name or email...',
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.clear_rounded, color: AppColors.textMuted),
                          onPressed: () {
                            _searchController.clear();
                            _performSearch('');
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Public Threads'),
                Tab(text: 'People'),
              ],
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.emerald))
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildPostListTab(),
                        _buildUserListTab(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostListTab() {
    if (_postResults.isEmpty) {
      return AppEmptyState(
        icon: Icons.forum_outlined,
        title: _activeQuery.isEmpty ? 'No public threads yet' : 'No threads match "$_activeQuery"',
        subtitle: 'Public threads shared from rooms appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: _postResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final item = _postResults[index];
        final type = item['type'] ?? 'thread';
        final name = item['name'] ?? 'Untitled Room';
        final accent = type == 'ai' ? AppColors.amber : AppColors.emerald;

        return AppSurfaceCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () {
            final room = Room(
              id: item['id'],
              name: name,
              type: type == 'ai'
                  ? RoomType.ai
                  : (type == 'private' ? RoomType.private : RoomType.thread),
              status: RoomStatus.open,
              ownerId: item['owner_id'] ?? '',
              createdAt: DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now(),
              isPublic: item['is_public'] ?? true,
            );
            final roomRepo = RepositoryProvider.of<RoomRepository>(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BlocProvider(
                  create: (_) => RoomChatBloc(roomRepo),
                  child: RoomChatScreen(room: room),
                ),
              ),
            );
          },
          child: Row(
            children: [
              AppModuleIconBadge(
                icon: type == 'ai' ? Icons.auto_awesome_rounded : Icons.groups_rounded,
                color: accent,
                size: 42,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Public discussion thread',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserListTab() {
    if (_userResults.isEmpty) {
      return AppEmptyState(
        icon: Icons.people_outline_rounded,
        title: _activeQuery.isEmpty ? 'No members found' : 'No people match "$_activeQuery"',
        subtitle: 'Search by name or email to start a chat.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: _userResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final user = _userResults[index];
        final fullName = user['full_name'] ?? 'Community Member';
        final email = user['email'] ?? '';
        final avatarUrl = user['avatar_url'] as String?;

        return AppSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
          onTap: () => _initiateChat(context, user['id'], fullName),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: AppColors.emeraldSoft,
                backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
                child: avatarUrl == null
                    ? const Icon(Icons.person_rounded, color: AppColors.emerald)
                    : null,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const AppModuleIconBadge(
                icon: Icons.forum_outlined,
                color: AppColors.amber,
                size: 38,
              ),
            ],
          ),
        );
      },
    );
  }
}
