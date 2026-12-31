import 'package:flutter_test/flutter_test.dart';
import 'package:localm/core/config/ai_gateway_config.dart';
import 'package:localm/core/services/cactus_service.dart';
import 'package:localm/core/services/offline_instruction_parser.dart';
import 'package:localm/features/ai/data/repositories/ai_repository_impl.dart';

void main() {
  group('OfflineInstructionParser', () {
    test('parses agricultural yellow rust query to krishibot_get_advice', () {
      final intent = OfflineInstructionParser.parse(
        'Suggest pesticide for Yellow Rust in wheat crop',
      );
      expect(intent, isNotNull);
      expect(intent!.toolName, 'krishibot_get_advice');
      expect(intent.args['crop_name'], 'wheat');
      expect(intent.args['topic'], 'pest');
    });

    test('normalizes paddy irrigation query to rice + irrigation', () {
      final intent = OfflineInstructionParser.parse(
        'How much irrigation water does paddy need?',
      );
      expect(intent, isNotNull);
      expect(intent!.toolName, 'krishibot_get_advice');
      expect(intent.args['crop_name'], 'rice');
      expect(intent.args['topic'], 'irrigation');
    });

    test('parses expense transaction into localbook_add_transaction', () {
      final intent = OfflineInstructionParser.parse(
        'Add expense 1200 for field irrigation',
      );
      expect(intent, isNotNull);
      expect(intent!.toolName, 'localbook_add_transaction');
      expect(intent.args['type'], 'expense');
      expect(intent.args['amount'], 1200.0);
      expect(intent.args['category'], 'irrigation');
    });

    test('parses income transaction into localbook_add_transaction', () {
      final intent = OfflineInstructionParser.parse(
        'Received income 15000 from crop sale',
      );
      expect(intent, isNotNull);
      expect(intent!.toolName, 'localbook_add_transaction');
      expect(intent.args['type'], 'income');
      expect(intent.args['amount'], 15000.0);
    });

    test('parses retail sale command into salesbuddy_log_sale', () {
      final intent = OfflineInstructionParser.parse(
        'Sold 5 bags of organic fertilizer at 350 rupees',
      );
      expect(intent, isNotNull);
      expect(intent!.toolName, 'salesbuddy_log_sale');
      expect(intent.args['item_name'], 'organic fertilizer');
      expect(intent.args['quantity'], 5);
      expect(intent.args['price'], 350.0);
    });

    test('parses inventory check and cash flow summary commands', () {
      final summaryIntent = OfflineInstructionParser.parse('Show cash flow summary');
      expect(summaryIntent?.toolName, 'localbook_get_summary');

      final stockIntent = OfflineInstructionParser.parse('Check current inventory levels');
      expect(stockIntent?.toolName, 'salesbuddy_get_inventory');
    });

    test('parses first-aid emergency query into medguide_get_first_aid', () {
      final intent = OfflineInstructionParser.parse('First aid for heat stroke dizziness');
      expect(intent, isNotNull);
      expect(intent!.toolName, 'medguide_get_first_aid');
    });
  });

  group('AiGatewayConfig & Tool Call Parser', () {
    test('provides verified Vercel AI Gateway defaults and local GGUF presets', () {
      expect(AiGatewayConfig.defaultBaseUrl, 'https://ai-gateway.vercel.sh/v1');
      expect(AiGatewayConfig.cloudModels, isNotEmpty);
      expect(AiGatewayConfig.cloudModels.any((m) => m.isFreeTier), isTrue);
      expect(AiGatewayConfig.localModels.length, greaterThanOrEqualTo(4));
      expect(
        AiGatewayConfig.localPresetById('smollm2-135m').hfUri,
        startsWith('hf://unsloth/SmolLM2-135M-Instruct-GGUF/'),
      );
    });

    test('parses single-quoted and double-quoted XML tool calls and strips tags', () {
      const sample = '''
Let me look that up.
<tool_call name="krishibot_get_advice" args='{"crop_name": "wheat", "topic": "pest"}' />
''';
      final calls = AiRepositoryImpl.parseToolCalls(sample);
      expect(calls.length, 1);
      expect(calls.first.name, 'krishibot_get_advice');
      expect(calls.first.args['crop_name'], 'wheat');
      expect(AiRepositoryImpl.stripToolCalls(sample), 'Let me look that up.');
    });

    test('parses Cactus Needle 3 structured tool-call JSON and metrics', () {
      const sampleJson = '''
{
  "type": "call",
  "confidence": 0.91,
  "reasoning": "User reported yellow rust in wheat.",
  "function_calls": [
    {"name": "krishibot_get_advice", "arguments": {"crop_name": "wheat", "topic": "pest"}}
  ],
  "prefill_tps": 640.5,
  "decode_tps": 255.2,
  "peak_ram_mb": 117.0
}
''';
      final parsed = CactusService.parseNeedleJson(sampleJson);
      expect(parsed.hasCalls, isTrue);
      expect(parsed.functionCalls.first.name, 'krishibot_get_advice');
      expect(parsed.functionCalls.first.args['crop_name'], 'wheat');
      expect(parsed.decodeTps, closeTo(255.2, 0.1));
      expect(parsed.peakRamMb, closeTo(117.0, 0.1));
    });
  });
}
