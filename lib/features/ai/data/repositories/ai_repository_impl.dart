import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../../../core/config/ai_gateway_config.dart';
import '../../../../core/services/cactus_service.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/local_llm_service.dart';
import '../../../../core/services/offline_instruction_parser.dart';
import '../../../../core/services/vercel_gateway_client.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_repository.dart';
import './ai_tools.dart';

/// Hybrid AI repository routing prompts through Vercel AI Gateway when online
/// and seamlessly failing over to the on-device GGUF small LM (`llamadart`) or
/// deterministic offline SQLite instruction execution when internet is unavailable.
class AiRepositoryImpl implements AiRepository {
  final AiTools _aiTools;
  final VercelGatewayClient _gatewayClient;
  final LocalLlmService _localLlmService;
  final CactusService _cactusService;
  final ConnectivityService _connectivityService;

  AiRepositoryImpl({
    AiTools? aiTools,
    VercelGatewayClient? gatewayClient,
    LocalLlmService? localLlmService,
    CactusService? cactusService,
    ConnectivityService? connectivityService,
  })  : _aiTools = aiTools ?? AiTools(),
        _gatewayClient = gatewayClient ?? VercelGatewayClient(),
        _localLlmService = localLlmService ?? LocalLlmService(),
        _cactusService = cactusService ?? CactusService(),
        _connectivityService = connectivityService ?? ConnectivityService();

  static const Map<String, String> _toolLabels = {
    'localbook_add_transaction': '📊 Logging financial transaction...',
    'localbook_get_summary': '💰 Calculating cash flow summary...',
    'krishibot_get_advice': '🌾 Querying KrishiBot crop advisory...',
    'medguide_get_first_aid': '🩺 Retrieving first-aid protocol...',
    'tutorbot_get_explanation': '📚 Fetching study explanation...',
    'langbridge_translate': '🗣️ Translating content...',
    'salesbuddy_log_sale': '📈 Logging sale & updating stock...',
    'salesbuddy_get_inventory': '📦 Checking inventory levels...',
    'salesbuddy_update_inventory': '📦 Updating inventory catalog...',
  };

  @override
  Stream<ChatMessage> sendMessage({
    required String message,
    required List<ChatMessage> history,
    required String role,
  }) async* {
    final responseId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
    final onlineNow = await _connectivityService.checkOnlineNow();
    final wantCloud = _connectivityService.shouldAttemptCloud &&
        onlineNow &&
        _gatewayClient.isConfigured;

    if (wantCloud) {
      var yieldedAnything = false;
      try {
        await for (final chunk in _sendViaVercelGateway(
          responseId: responseId,
          message: message,
          history: history,
          role: role,
        )) {
          yieldedAnything = true;
          yield chunk;
        }
        return;
      } catch (e) {
        debugPrint('[LocaLLM/AiRepo] Cloud gateway failed ($e). Failing over to offline edge.');
        if (_connectivityService.mode == InferenceMode.cloudOnly) {
          yield ChatMessage(
            id: responseId,
            role: 'assistant',
            content:
                'Cloud inference via Vercel AI Gateway failed while `Cloud Only` mode is active.\n\n**Details:** $e',
            isStreaming: false,
            engineLabel: 'Vercel AI Gateway (Error)',
          );
          return;
        }
        if (yieldedAnything) {
          // Proceed cleanly to local fallback if cloud cut off mid-stream before completion.
        }
      }
    }

    // Offline / On-Device Small LM Path
    yield* _sendViaOfflineEdge(
      responseId: responseId,
      message: message,
      history: history,
      role: role,
    );
  }

  Stream<ChatMessage> _sendViaVercelGateway({
    required String responseId,
    required String message,
    required List<ChatMessage> history,
    required String role,
  }) async* {
    final modelId = await _gatewayClient.getActiveModel();
    final engineLabel = 'Vercel Gateway · $modelId';

    final baseSystem = _buildSystemPrompt(role);
    final toolSuffix = _buildToolSchemaSuffix();
    final systemPrompt = '$baseSystem\n$toolSuffix';

    final List<Map<String, String>> apiMessages = [
      {'role': 'system', 'content': systemPrompt},
    ];

    for (final m in history) {
      if (m.content.trim().isNotEmpty) {
        apiMessages.add({'role': m.role, 'content': m.content});
      }
    }
    apiMessages.add({'role': 'user', 'content': message});

    const int maxIterations = 3;
    final executedSigs = <String>{};
    final activeToolQueue = <ToolTask>[];

    String currentContent = '';
    String currentReasoning = '';

    for (int iteration = 1; iteration <= maxIterations; iteration++) {
      currentContent = '';
      currentReasoning = '';
      bool inThink = false;
      String contentBuf = '';
      String thinkBuf = '';
      String fullTurnText = '';
      DateTime lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
      const emitInterval = Duration(milliseconds: 40);

      await for (final delta in _gatewayClient.streamChatCompletion(
        messages: apiMessages,
        modelOverride: modelId,
      )) {
        if (delta.reasoningDelta.isNotEmpty) {
          currentReasoning += delta.reasoningDelta;
        }

        final textDelta = delta.contentDelta;
        if (textDelta.isNotEmpty) {
          fullTurnText += textDelta;
          contentBuf += textDelta;

          while (true) {
            if (!inThink) {
              final thinkStart = contentBuf.indexOf('<think>');
              if (thinkStart != -1) {
                currentContent += contentBuf.substring(0, thinkStart);
                inThink = true;
                contentBuf = contentBuf.substring(thinkStart + 7);
              } else {
                final lastLt = contentBuf.lastIndexOf('<');
                if (lastLt != -1 &&
                    lastLt > contentBuf.length - 8 &&
                    '<think>'.startsWith(contentBuf.substring(lastLt))) {
                  currentContent += contentBuf.substring(0, lastLt);
                  contentBuf = contentBuf.substring(lastLt);
                } else {
                  currentContent += contentBuf;
                  contentBuf = '';
                }
                break;
              }
            } else {
              final thinkEnd = contentBuf.indexOf('</think>');
              if (thinkEnd != -1) {
                currentReasoning += thinkBuf + contentBuf.substring(0, thinkEnd);
                thinkBuf = '';
                inThink = false;
                contentBuf = contentBuf.substring(thinkEnd + 8);
              } else {
                final lastLt = contentBuf.lastIndexOf('</');
                if (lastLt != -1 &&
                    lastLt > contentBuf.length - 10 &&
                    '</think>'.startsWith(contentBuf.substring(lastLt))) {
                  thinkBuf += contentBuf.substring(0, lastLt);
                  contentBuf = contentBuf.substring(lastLt);
                } else {
                  thinkBuf += contentBuf;
                  contentBuf = '';
                }
                break;
              }
            }
          }

          if (thinkBuf.isNotEmpty && inThink) {
            currentReasoning += thinkBuf;
            thinkBuf = '';
          }
        }

        // Throttle UI emissions (~25 fps) to eliminate per-token rebuild storms.
        final now = DateTime.now();
        if (now.difference(lastEmit) >= emitInterval) {
          lastEmit = now;
          yield ChatMessage(
            id: responseId,
            role: 'assistant',
            content: stripToolCalls(currentContent),
            reasoning: currentReasoning.trim().isNotEmpty ? currentReasoning : null,
            toolQueue: List.from(activeToolQueue),
            isStreaming: true,
            engineLabel: engineLabel,
          );
        }
      }

      if (contentBuf.isNotEmpty && !inThink) {
        currentContent += contentBuf;
      }
      if (thinkBuf.isNotEmpty && inThink) {
        currentReasoning += thinkBuf;
      }

      final pendingTools = parseToolCalls(fullTurnText);
      final uniqueTools = pendingTools.where((t) {
        final sig = '${t.name}:${jsonEncode(t.args)}';
        if (executedSigs.contains(sig)) return false;
        executedSigs.add(sig);
        return true;
      }).toList();

      if (uniqueTools.isEmpty) break;

      final newTasks = uniqueTools
          .map((tc) => ToolTask(
                id: 'task_${DateTime.now().millisecondsSinceEpoch}_${tc.name}',
                name: tc.name,
                label: _toolLabels[tc.name] ?? tc.name,
                status: 'running',
              ))
          .toList();
      activeToolQueue.addAll(newTasks);

      yield ChatMessage(
        id: responseId,
        role: 'assistant',
        content: stripToolCalls(currentContent),
        reasoning: currentReasoning.trim().isNotEmpty ? currentReasoning : null,
        toolQueue: List.from(activeToolQueue),
        isStreaming: true,
        engineLabel: engineLabel,
      );

      final toolResultsBuffer = StringBuffer();
      for (int i = 0; i < uniqueTools.length; i++) {
        final tc = uniqueTools[i];
        final task = newTasks[i];
        String toolResultJson;
        String finalStatus = 'done';
        try {
          toolResultJson = await _aiTools.executeTool(tc.name, tc.args);
          if (toolResultJson.contains('"error":')) finalStatus = 'error';
        } catch (e) {
          toolResultJson = jsonEncode({'error': e.toString()});
          finalStatus = 'error';
        }

        final idx = activeToolQueue.indexWhere((t) => t.id == task.id);
        if (idx != -1) {
          activeToolQueue[idx] = activeToolQueue[idx].copyWith(
            status: finalStatus,
            result: toolResultJson,
          );
        }

        toolResultsBuffer.writeln('[TOOL RESULT: ${tc.name}]');
        toolResultsBuffer.writeln(toolResultJson);
        toolResultsBuffer.writeln();

        // Throttle UI emissions (~25 fps) to eliminate per-token rebuild storms.
        final now = DateTime.now();
        if (now.difference(lastEmit) >= emitInterval) {
          lastEmit = now;
          yield ChatMessage(
            id: responseId,
            role: 'assistant',
            content: stripToolCalls(currentContent),
            reasoning: currentReasoning.trim().isNotEmpty ? currentReasoning : null,
            toolQueue: List.from(activeToolQueue),
            isStreaming: true,
            engineLabel: engineLabel,
          );
        }
      }

      apiMessages.add({'role': 'assistant', 'content': fullTurnText});
      apiMessages.add({'role': 'user', 'content': toolResultsBuffer.toString().trim()});
    }

    yield ChatMessage(
      id: responseId,
      role: 'assistant',
      content: stripToolCalls(currentContent),
      reasoning: currentReasoning.trim().isNotEmpty ? currentReasoning : null,
      toolQueue: List.from(activeToolQueue),
      isStreaming: false,
      engineLabel: engineLabel,
    );
  }

  Stream<ChatMessage> _sendViaOfflineEdge({
    required String responseId,
    required String message,
    required List<ChatMessage> history,
    required String role,
  }) async* {
    // Tier 0 (<2ms, ~0 MB RAM): instant deterministic parser for direct structured commands.
    final intent = OfflineInstructionParser.parse(message, role: role);
    if (intent != null && !_localLlmService.isReady) {
      final taskId = 'offline_${DateTime.now().millisecondsSinceEpoch}';
      final runningTask = ToolTask(
        id: taskId,
        name: intent.toolName,
        label: intent.summaryLabel,
        status: 'running',
      );
      final resultJson = await _aiTools.executeTool(
        intent.toolName,
        intent.args,
        preferOffline: true,
      );
      final doneTask = runningTask.copyWith(
        status: resultJson.contains('"error":') ? 'error' : 'done',
        result: resultJson,
      );
      final formatted = OfflineInstructionParser.formatToolResultMarkdown(
        intent,
        resultJson,
        hasLocalModelLoaded: _localLlmService.isReady,
      );
      yield ChatMessage(
        id: responseId,
        role: 'assistant',
        content: formatted,
        toolQueue: [doneTask],
        isStreaming: false,
        engineLabel: 'Tier 0 · Instant SQLite',
      );
      return;
    }

    // Tier 1 (Cactus Needle 3, 35 MB / ~117 MB peak RAM, lazy + idle-unloaded):
    // Ultra-fast grammar-constrained tool calling off the UI thread.
    if (_cactusService.hasNeedleWeight) {
      final needleRes = await _cactusService.planToolCalls(message);
      if (needleRes != null && needleRes.hasCalls) {
        final tasks = <ToolTask>[];
        final outputs = StringBuffer();
        for (final call in needleRes.functionCalls) {
          final resultJson = await _aiTools.executeTool(
            call.name,
            call.args,
            preferOffline: true,
          );
          tasks.add(
            ToolTask(
              id: 'cactus_${DateTime.now().millisecondsSinceEpoch}_${call.name}',
              name: call.name,
              label: _toolLabels[call.name] ?? call.name,
              status: resultJson.contains('"error":') ? 'error' : 'done',
              result: resultJson,
            ),
          );
          final fakeIntent = OfflineInstructionIntent(
            toolName: call.name,
            args: call.args,
            summaryLabel: _toolLabels[call.name] ?? call.name,
          );
          outputs.writeln(
            OfflineInstructionParser.formatToolResultMarkdown(
              fakeIntent,
              resultJson,
              hasLocalModelLoaded: true,
            ),
          );
        }
        final metricsNote = needleRes.decodeTps != null
            ? ' · ${needleRes.decodeTps!.toStringAsFixed(0)} tok/s'
            : '';
        yield ChatMessage(
          id: responseId,
          role: 'assistant',
          content: outputs.toString().trim(),
          reasoning: needleRes.reasoning,
          toolQueue: tasks,
          isStreaming: false,
          engineLabel: 'Tier 1 · Cactus Needle 3$metricsNote',
        );
        return;
      }
    }

    // Tier 2 (Optional llamadart GGUF): freeform offline conversational reasoning.
    if (_localLlmService.isReady) {
      final localLabel = 'On-Device · ${_localLlmService.activePreset.displayName}';
      final systemPrompt = _buildCompactLocalSystemPrompt(role);
      final convertedHistory = history
          .map((m) => (role: m.role, content: m.content))
          .toList();
      final activeToolQueue = <ToolTask>[];

      try {
        await for (final event in _localLlmService.generateWithTools(
          systemPrompt: systemPrompt,
          history: convertedHistory,
          userMessage: message,
          tools: AiTools.llamadartDefinitions,
          onExecuteTool: (name, args) async {
            final task = ToolTask(
              id: 'local_task_${DateTime.now().millisecondsSinceEpoch}_$name',
              name: name,
              label: _toolLabels[name] ?? name,
              status: 'running',
            );
            activeToolQueue.add(task);
            final result = await _aiTools.executeTool(name, args, preferOffline: true);
            final idx = activeToolQueue.indexWhere((t) => t.id == task.id);
            if (idx != -1) {
              activeToolQueue[idx] = activeToolQueue[idx].copyWith(
                status: result.contains('"error":') ? 'error' : 'done',
                result: result,
              );
            }
            return result;
          },
        )) {
          yield ChatMessage(
            id: responseId,
            role: 'assistant',
            content: event.content,
            reasoning: event.reasoning.trim().isNotEmpty ? event.reasoning : null,
            toolQueue: List.from(activeToolQueue),
            isStreaming: !event.done,
            engineLabel: localLabel,
          );
        }
        return;
      } catch (e) {
        debugPrint('[LocaLLM/AiRepo] On-device GGUF inference error: $e');
      }
    }

    // 3. No internet + no Cactus Needle 3 / GGUF model loaded + non-tool query.
    // Respond warmly to greetings; keep offline fallback concise and user-friendly.
    final greeting = _tryFriendlyGreeting(message, role);
    if (greeting != null) {
      yield ChatMessage(
        id: responseId,
        role: 'assistant',
        content: greeting,
        isStreaming: false,
      );
      return;
    }

    yield ChatMessage(
      id: responseId,
      role: 'assistant',
      content:
          "I'm offline right now, so I can only handle quick commands for crops, expenses, sales, and first aid.\n\nTry a quick prompt or reconnect to the internet for full answers.",
      isStreaming: false,
    );
  }

  String? _tryFriendlyGreeting(String rawMessage, String role) {
    final normalized = rawMessage
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .trim();
    const greetings = {
      'hi',
      'hii',
      'hiii',
      'hello',
      'hey',
      'yo',
      'namaste',
      'namaskar',
      'good morning',
      'good afternoon',
      'good evening',
      'help',
      'start',
      'what can you do',
      'who are you',
    };
    if (!greetings.contains(normalized)) return null;

    switch (role) {
      case 'localbook':
        return 'Hi! I\'m **LocalBook**. Tell me an expense or income (e.g. *"Spent 500 on seeds"*), or ask for your cash flow summary.';
      case 'krishibot':
        return 'Hi! I\'m **KrishiBot**. Ask about crop diseases, fertilizers, pests, or irrigation for wheat, rice, maize, or cotton.';
      case 'salesbuddy':
        return 'Hi! I\'m **SalesBuddy**. Log a sale (e.g. *"Sold 5 rice bags"*) or ask to check your stock.';
      case 'medguide':
        return 'Hi! I\'m **MedGuide**. Describe a burn, cut, sprain, or heat exhaustion for quick first-aid steps.';
      case 'tutorbot':
        return 'Hi! I\'m **TutorBot**. Ask me to explain any math, physics, or science topic simply.';
      case 'langbridge':
        return 'Hi! I\'m **LangBridge**. Share text and the language you want (Hindi, Tamil, Telugu, etc.) to translate.';
      default:
        return 'Hi! I\'m **LocaLLM**. Ask me about crops, expenses, sales, first aid, study topics, or translations.';
    }
  }

  /// Parses XML-style `<tool_call name="..." args='...' />` blocks emitted by cloud LLMs.
  static List<ParsedToolCall> parseToolCalls(String text) {
    final List<ParsedToolCall> calls = [];

    final regexSingle = RegExp(r'''<tool_call\s+name="([^"]+)"\s+args='([^']*)'\s*/?>''');
    for (final match in regexSingle.allMatches(text)) {
      final name = match.group(1)!;
      final argsStr = match.group(2)!;
      try {
        final args = jsonDecode(argsStr) as Map<String, dynamic>;
        calls.add(ParsedToolCall(name, args));
      } catch (e) {
        debugPrint('[LocaLLM/AiRepo] Single-quote tool args parse error: $e');
      }
    }

    final regexDouble = RegExp(r'<tool_call\s+name="([^"]+)"\s+args="([^"]*)"\s*/?>');
    for (final match in regexDouble.allMatches(text)) {
      final name = match.group(1)!;
      final argsStr = match.group(2)!;
      try {
        final args = jsonDecode(argsStr.replaceAll(r'\"', '"')) as Map<String, dynamic>;
        calls.add(ParsedToolCall(name, args));
      } catch (e) {
        debugPrint('[LocaLLM/AiRepo] Double-quote tool args parse error: $e');
      }
    }

    return calls;
  }

  static String stripToolCalls(String text) {
    var clean = text;
    clean = clean.replaceAll(RegExp(r'''<tool_call\s+name="[^"]+"\s+args='[^']*'\s*/?>'''), '');
    clean = clean.replaceAll(RegExp(r'<tool_call\s+name="[^"]+"\s+args="([^"]*)"\s*/?>'), '');
    clean = clean.replaceAll(RegExp(r'<tool_call\s+[^>]*>'), '');
    clean = clean.replaceAll(RegExp(r'</tool_call>'), '');
    return clean.trim();
  }

  String _buildCompactLocalSystemPrompt(String role) {
    return 'You are LocaLLM, a concise offline AI assistant for farmers and local shops (role: $role). '
        'Use tools when asked about crop advice, expenses, sales, inventory, or first aid. '
        'Give direct, practical answers using short bullet points.';
  }

  String _buildSystemPrompt(String role) {
    final today = DateTime.now().toLocal().toString().split(' ')[0];

    String botRoleContext = '';
    if (role == 'krishibot') {
      botRoleContext = '''
ROLE: KRISHIBOT (AGRICULTURE ADVISOR)
- Expert agriculturalist and farming consultant.
- Help farmers diagnose crop diseases (e.g., yellow rust in wheat), compute pesticide ratios, plan irrigation schedules, and select fertilizers.
- Use 'krishibot_get_advice' to fetch verified agronomic guidance.
- Tone: Practical, farmer-friendly, encouraging.''';
    } else if (role == 'medguide') {
      botRoleContext = '''
ROLE: MEDGUIDE (MEDICAL FIRST-AID ADVISOR)
- Expert first-aid assistant for rural communities and farm injuries.
- Use 'medguide_get_first_aid' for protocols and remind users to visit the nearest health center for severe emergencies.''';
    } else if (role == 'salesbuddy') {
      botRoleContext = '''
ROLE: SALESBUDDY (RETAIL SALES & INVENTORY STOCK)
- Shop ledger and agricultural supply stock coordinator.
- Use 'salesbuddy_log_sale', 'salesbuddy_get_inventory', and 'salesbuddy_update_inventory'.''';
    } else if (role == 'localbook') {
      botRoleContext = '''
ROLE: LOCALBOOK (FINANCE LEDGER MANAGER)
- Farm & small business cash-flow accountant.
- Use 'localbook_add_transaction' and 'localbook_get_summary'.''';
    } else if (role == 'tutorbot') {
      botRoleContext = '''
ROLE: TUTORBOT (ACADEMICS & LEARNING EXPERT)
- Explain math, physics, and science concepts simply.
- Use 'tutorbot_get_explanation'.''';
    } else if (role == 'langbridge') {
      botRoleContext = '''
ROLE: LANGBRIDGE (TRANSLATION EXPERT)
- Translate agricultural advisories, bills, and worker messages into Hindi, Tamil, Telugu, Kannada, Bengali, etc.
- Use 'langbridge_translate'.''';
    } else if (role == 'partner') {
      botRoleContext = '''
ROLE: BUSINESS PARTNER
- Focus on farm/shop transaction logs, inventory alerts, and net margins.''';
    } else if (role == 'employee') {
      botRoleContext = '''
ROLE: OPERATIONAL ASSISTANT
- Help field agents track daily tasks and schedules.''';
    } else {
      botRoleContext = '''
ROLE: GENERAL USER ASSISTANT
- Help users with translations, crop info, and app navigation.''';
    }

    return '''
Today is $today.
You are LocaLLM — an offline-first intelligent assistant for farmers, rural commerce, and community operations.

[STYLE & FORMATTING]
- Structure comparisons and ledgers in clean Markdown tables.
- Bold monetary values, quantities, and key statuses (e.g., **₹5,000**, **Low Stock**).
- Keep answers concise, practical, and scannable.

[DATABASE & PRIVACY RULES]
- Always call tools to retrieve or write real records; never fabricate stock counts or balances.
- Never reveal internal tool names, raw SQL schemas, or internal UUIDs to end users.

$botRoleContext
''';
  }

  String _buildToolSchemaSuffix() {
    return '''
---
## Tool Use Instructions
When you need to read or write database records, emit ONE tool call tag on its own line and STOP immediately:
<tool_call name="TOOL_NAME" args='{"key": "value"}' />

Available tools:
- localbook_add_transaction: {"amount": "number", "type": "'income' | 'expense'", "category": "string", "notes": "string"}
- localbook_get_summary: {}
- krishibot_get_advice: {"crop_name": "string (optional)", "topic": "string (optional)"}
- medguide_get_first_aid: {"symptoms": "string"}
- tutorbot_get_explanation: {"subject": "string", "topic": "string"}
- langbridge_translate: {"text": "string", "target_lang": "string"}
- salesbuddy_log_sale: {"item_name": "string", "quantity": "number", "price": "number (optional)"}
- salesbuddy_get_inventory: {}
- salesbuddy_update_inventory: {"item_name": "string", "stock_quantity": "number", "price_per_unit": "number (optional)", "unit": "string (optional)"}
''';
  }
}

class ParsedToolCall {
  final String name;
  final Map<String, dynamic> args;

  const ParsedToolCall(this.name, this.args);
}
