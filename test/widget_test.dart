import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:localm/core/config/ai_gateway_config.dart';
import 'package:localm/core/services/cactus_service.dart';
import 'package:localm/core/services/connectivity_service.dart';
import 'package:localm/core/services/local_llm_service.dart';
import 'package:localm/core/services/vercel_gateway_client.dart';
import 'package:localm/features/ai/presentation/screens/ai_hub_screen.dart';

void main() {
  testWidgets('AiHubScreen renders all 6 LocaLLM specialized bots and settings icon', (WidgetTester tester) async {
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
        child: const MaterialApp(
          home: AiHubScreen(),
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
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(AiGatewayConfig.defaultModel, 'google/gemini-2.5-flash-lite');
  });
}
