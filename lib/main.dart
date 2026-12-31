import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_gate.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/profile/data/repositories/profile_repository_impl.dart';
import 'features/profile/domain/repositories/profile_repository.dart';
import 'features/profile/presentation/bloc/profile_bloc.dart';
import 'features/ai/domain/repositories/ai_repository.dart';
import 'features/ai/data/repositories/ai_repository_impl.dart';
import 'features/ai/data/repositories/ai_tools.dart';
import 'features/ai/presentation/bloc/ai_chat_bloc.dart';
import 'features/rooms/domain/repositories/room_repository.dart';
import 'features/rooms/data/repositories/room_repository_impl.dart';
import 'features/rooms/presentation/bloc/rooms_bloc.dart';
import 'features/rooms/presentation/bloc/events/rooms_event.dart';
import 'features/home/domain/repositories/post_repository.dart';
import 'features/home/data/repositories/post_repository_impl.dart';
import 'features/home/presentation/bloc/posts_bloc.dart';
import 'features/home/presentation/bloc/events/posts_event.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/data/theme_data.dart';
import 'core/theme/data/theme_repository.dart';
import 'core/theme/bloc/theme_bloc.dart';
import 'core/theme/bloc/theme_state.dart';
import 'core/sync/sync_service.dart';
import 'core/services/cactus_service.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/guest_mode_service.dart';
import 'core/services/local_llm_service.dart';
import 'core/services/vercel_gateway_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  // Render first frame immediately; warm lightweight services asynchronously post-boot.
  final connectivityService = ConnectivityService();
  final guestModeService = GuestModeService();
  final localLlmService = LocalLlmService();
  final cactusService = CactusService();
  final gatewayClient = VercelGatewayClient();

  runApp(
    MyApp(
      connectivityService: connectivityService,
      guestModeService: guestModeService,
      localLlmService: localLlmService,
      cactusService: cactusService,
      gatewayClient: gatewayClient,
    ),
  );

  unawaited(connectivityService.initialize());
  unawaited(guestModeService.initialize());
  unawaited(localLlmService.initializePreferences());
  unawaited(cactusService.refreshStatus());
}

final supabase = Supabase.instance.client;

class MyApp extends StatelessWidget {
  final ConnectivityService? connectivityService;
  final GuestModeService? guestModeService;
  final LocalLlmService? localLlmService;
  final CactusService? cactusService;
  final VercelGatewayClient? gatewayClient;

  const MyApp({
    super.key,
    this.connectivityService,
    this.guestModeService,
    this.localLlmService,
    this.cactusService,
    this.gatewayClient,
  });

  @override
  Widget build(BuildContext context) {
    final activeConnectivity = connectivityService ?? ConnectivityService();
    final activeGuestMode = guestModeService ?? GuestModeService();
    final activeLocalLlm = localLlmService ?? LocalLlmService();
    final activeCactus = cactusService ?? CactusService();
    final activeGateway = gatewayClient ?? VercelGatewayClient();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ConnectivityService>.value(value: activeConnectivity),
        ChangeNotifierProvider<GuestModeService>.value(value: activeGuestMode),
        ChangeNotifierProvider<LocalLlmService>.value(value: activeLocalLlm),
        ChangeNotifierProvider<CactusService>.value(value: activeCactus),
        RepositoryProvider<VercelGatewayClient>.value(value: activeGateway),
        RepositoryProvider<SyncService>(
          create: (context) => SyncService(supabase)..checkAndSync(),
        ),
        RepositoryProvider<AuthRepository>(
          create: (context) => AuthRepositoryImpl(supabase),
        ),
        RepositoryProvider<ProfileRepository>(
          create: (context) => ProfileRepositoryImpl(supabase),
        ),
        RepositoryProvider<AiRepository>(
          create: (context) => AiRepositoryImpl(
            aiTools: AiTools(client: supabase),
            gatewayClient: activeGateway,
            localLlmService: activeLocalLlm,
            cactusService: activeCactus,
            connectivityService: activeConnectivity,
          ),
        ),
        RepositoryProvider<RoomRepository>(
          create: (context) => RoomRepositoryImpl(
            supabase,
            gatewayClient: activeGateway,
            localLlmService: activeLocalLlm,
            connectivityService: activeConnectivity,
          ),
        ),
        RepositoryProvider<PostRepository>(
          create: (context) => PostRepositoryImpl(supabase),
        ),
        RepositoryProvider<ThemeRepository>(
          create: (context) => ThemeRepository(
            syncService: RepositoryProvider.of<SyncService>(context),
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (context) => AuthBloc(
              RepositoryProvider.of<AuthRepository>(context),
            ),
          ),
          BlocProvider<ProfileBloc>(
            create: (context) => ProfileBloc(
              RepositoryProvider.of<ProfileRepository>(context),
              supabase,
              RepositoryProvider.of<SyncService>(context),
            ),
          ),
          BlocProvider<AiChatBloc>(
            create: (context) => AiChatBloc(
              aiRepository: RepositoryProvider.of<AiRepository>(context),
            ),
          ),
          BlocProvider<RoomsBloc>(
            create: (context) => RoomsBloc(
              RepositoryProvider.of<RoomRepository>(context),
            )..add(LoadMyRooms()),
          ),
          BlocProvider<PostsBloc>(
            create: (context) => PostsBloc(
              RepositoryProvider.of<PostRepository>(context),
            )..add(LoadFeed()),
          ),
          BlocProvider<ThemeBloc>(
            create: (context) => ThemeBloc(
              themeRepository: RepositoryProvider.of<ThemeRepository>(context),
              profileBloc: BlocProvider.of<ProfileBloc>(context),
            ),
          ),
        ],
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            ThemeData activeTheme = AppThemeData.darkTheme;
            if (state is ThemeLoaded) {
              activeTheme = state.themeData;
            }

            return MaterialApp(
              title: 'LocaLLM',
              debugShowCheckedModeBanner: false,
              theme: activeTheme,
              darkTheme: AppThemeData.getTheme(AppTheme.dark),
              home: const AuthGate(),
            );
          },
        ),
      ),
    );
  }
}
