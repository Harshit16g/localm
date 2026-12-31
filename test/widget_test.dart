import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:localm/core/config/ai_gateway_config.dart';
import 'package:localm/core/services/cactus_service.dart';
import 'package:localm/core/services/connectivity_service.dart';
import 'package:localm/core/services/guest_mode_service.dart';
import 'package:localm/core/services/local_llm_service.dart';
import 'package:localm/core/services/vercel_gateway_client.dart';
import 'package:localm/core/theme/data/theme_data.dart';
import 'package:localm/features/ai/data/repositories/ai_repository_impl.dart';
import 'package:localm/features/ai/data/repositories/ai_tools.dart';
import 'package:localm/features/ai/presentation/screens/ai_hub_screen.dart';
import 'package:localm/features/auth/domain/repositories/auth_repository.dart';
import 'package:localm/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:localm/features/auth/presentation/bloc/events/auth_event.dart';
import 'package:localm/features/auth/presentation/bloc/states/auth_state.dart';
import 'package:localm/features/auth/presentation/screens/auth_screen.dart';
import 'package:localm/features/rooms/domain/entities/room_message.dart';
import 'package:localm/features/rooms/presentation/widgets/proposal_card.dart';
import 'package:localm/shared/widgets/app_components.dart';
import 'package:localm/shared/widgets/auth_button.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthResponse, SupabaseClient;

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthResponse> signInWithEmail({required String email, required String password}) async =>
      AuthResponse();

  @override
  Future<AuthResponse> signInWithGoogle() async => AuthResponse();

  @override
  Future<void> signOut() async {}

  @override
  Future<AuthResponse> signUp({required String email, required String password}) async =>
      AuthResponse();
}

void main() {
  testWidgets('AiHubScreen renders all 6 LocaLLM modules cleanly without internal gateway pill',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.darkTheme,
        home: const AiHubScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Hub'), findsOneWidget);
    expect(find.text('KrishiBot'), findsOneWidget);
    expect(find.text('LocalBook'), findsOneWidget);
    expect(find.text('SalesBuddy'), findsOneWidget);
    expect(find.text('MedGuide'), findsOneWidget);
    expect(find.text('TutorBot'), findsOneWidget);
    expect(find.text('LangBridge'), findsOneWidget);
    expect(find.textContaining('Vercel AI Gateway'), findsNothing);
    expect(find.textContaining('Auto Routing'), findsNothing);
    expect(find.byIcon(Icons.agriculture_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(AiGatewayConfig.defaultModel, 'google/gemini-2.5-flash-lite');
  });

  test('Offline greeting to LocalBook returns concise friendly reply with no developer text',
      () async {
    final connectivity = ConnectivityService();
    final repo = AiRepositoryImpl(
      aiTools: AiTools(client: SupabaseClient('https://example.supabase.co', 'test-anon-key')),
      connectivityService: connectivity,
    );
    await connectivity.setInferenceMode(InferenceMode.offlineLocal);
    addTearDown(connectivity.dispose);

    final messages = await repo
        .sendMessage(message: 'Hi', history: const [], role: 'localbook')
        .toList();

    expect(messages, isNotEmpty);
    final last = messages.last;
    expect(last.isStreaming, isFalse);
    expect(last.content, contains('LocalBook'));
    expect(last.content, isNot(contains('needle3.cact')));
    expect(last.content, isNot(contains('/sdcard/cactus')));
    expect(last.content, isNot(contains('Vercel AI Gateway')));
  });

  testWidgets('ProposalCard renders status pill and triggers Approve/Reject callbacks',
      (WidgetTester tester) async {
    var approved = false;
    var rejected = false;
    final msg = RoomMessage(
      id: 'm1',
      roomId: 'r1',
      senderId: 'u1',
      content: 'Irrigate paddy field tomorrow morning.',
      isProposal: true,
      proposalStatus: ProposalStatus.pending,
      createdAt: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.darkTheme,
        home: Scaffold(
          body: ProposalCard(
            message: msg,
            onApprove: () => approved = true,
            onReject: () => rejected = true,
          ),
        ),
      ),
    );

    expect(find.text('Pending Review'), findsOneWidget);
    await tester.tap(find.text('Approve & Post'));
    expect(approved, isTrue);
    await tester.tap(find.text('Reject'));
    expect(rejected, isTrue);
  });

  testWidgets('AuthButton enforces disabled semantics when onPressed is null',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.darkTheme,
        home: const Scaffold(
          body: AuthButton(
            onPressed: null,
            style: AuthButtonStyle.solid,
            child: Text('Disabled'),
          ),
        ),
      ),
    );

    final semantics = tester.getSemantics(find.byType(AuthButton));
    expect(semantics.label, contains('Disabled'));
    expect(find.byType(AppEmptyState), findsNothing);
  });

  testWidgets('AiHubScreen fits cleanly at compact 375x812 mobile width',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final connectivity = ConnectivityService();
    final localLlm = LocalLlmService();
    final cactus = CactusService();
    final gateway = VercelGatewayClient();
    addTearDown(connectivity.dispose);
    addTearDown(localLlm.dispose);
    addTearDown(cactus.dispose);
    addTearDown(gateway.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityService>.value(value: connectivity),
          ChangeNotifierProvider<LocalLlmService>.value(value: localLlm),
          ChangeNotifierProvider<CactusService>.value(value: cactus),
          RepositoryProvider<VercelGatewayClient>.value(value: gateway),
        ],
        child: MaterialApp(
          theme: AppThemeData.darkTheme,
          home: const AiHubScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('AuthScreen fits compact 375x812 width and enables Guest Mode',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final guestMode = GuestModeService();
    addTearDown(guestMode.dispose);
    final authBloc = AuthBloc(_FakeAuthRepository());
    addTearDown(authBloc.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GuestModeService>.value(value: guestMode),
          BlocProvider<AuthBloc>.value(value: authBloc),
        ],
        child: MaterialApp(
          theme: AppThemeData.darkTheme,
          home: const AuthScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(guestMode.isGuest, isFalse);
    expect(find.text('Continue as Guest (Local AI)'), findsOneWidget);
    expect(find.text('Offline Ready'), findsOneWidget);
    expect(find.text('Cactus Edge'), findsOneWidget);

    await tester.tap(find.text('Continue as Guest (Local AI)'));
    await tester.pump();
    expect(guestMode.isGuest, isTrue);
  });

  test('AuthState copyWith clears errorMessage and signInType when requested', () {
    const initial = AuthState(
      isLoading: true,
      errorMessage: 'Bad credentials',
      signInType: AuthSignInType.email,
    );
    final cleared = initial.copyWith(
      isLoading: false,
      clearError: true,
      clearSignInType: true,
    );
    expect(cleared.isLoading, isFalse);
    expect(cleared.errorMessage, isNull);
    expect(cleared.signInType, isNull);
    expect(cleared.authSucceeded, isFalse);
  });
}
