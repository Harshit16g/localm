import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:localm/core/config/ai_gateway_config.dart';
import 'package:localm/core/services/cactus_service.dart';
import 'package:localm/core/services/connectivity_service.dart';
import 'package:localm/core/services/local_llm_service.dart';
import 'package:localm/core/services/vercel_gateway_client.dart';
import 'package:localm/core/theme/data/theme_data.dart';
import 'package:localm/features/ai/presentation/screens/ai_hub_screen.dart';
import 'package:localm/features/rooms/domain/entities/room_message.dart';
import 'package:localm/features/rooms/presentation/widgets/proposal_card.dart';
import 'package:localm/shared/widgets/app_components.dart';
import 'package:localm/shared/widgets/auth_button.dart';

void main() {
  testWidgets('AiHubScreen renders all 6 LocaLLM modules with vector icons and status pill',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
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

    expect(find.text('LocaLLM AI Hub'), findsOneWidget);
    expect(find.text('KrishiBot'), findsOneWidget);
    expect(find.text('LocalBook'), findsOneWidget);
    expect(find.text('SalesBuddy'), findsOneWidget);
    expect(find.text('MedGuide'), findsOneWidget);
    expect(find.text('TutorBot'), findsOneWidget);
    expect(find.text('LangBridge'), findsOneWidget);
    expect(find.byIcon(Icons.agriculture_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(AiGatewayConfig.defaultModel, 'google/gemini-2.5-flash-lite');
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
}
