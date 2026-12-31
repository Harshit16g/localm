import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/ai_gateway_config.dart';

enum LocalModelStatus {
  unloaded,
  downloading,
  loading,
  ready,
  error,
}

/// Manages on-device GGUF small language model lifecycle via `llamadart` (`llama.cpp`).
/// Supports downloading from HuggingFace (`hf://...`), loading local `.gguf` files,
/// streaming chat responses, and executing structured tool calls without internet.
class LocalLlmService extends ChangeNotifier {
  static const String _activePresetPrefKey = 'locallm_local_preset_id';
  static const String _customPathPrefKey = 'locallm_local_custom_path';

  LlamaEngine? _engine;
  LocalModelStatus _status = LocalModelStatus.unloaded;
  double _downloadProgress = 0.0;
  String _activePresetId = AiGatewayConfig.defaultLocalModelId;
  String? _customModelPath;
  String? _lastError;

  LocalModelStatus get status => _status;
  double get downloadProgress => _downloadProgress;
  String get activePresetId => _activePresetId;
  String? get customModelPath => _customModelPath;
  String? get lastError => _lastError;
  bool get isReady => _status == LocalModelStatus.ready && _engine != null && _engine!.isReady;

  LocalLlmModelPreset get activePreset => AiGatewayConfig.localPresetById(_activePresetId);

  Future<void> initializePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _activePresetId = prefs.getString(_activePresetPrefKey) ?? AiGatewayConfig.defaultLocalModelId;
      _customModelPath = prefs.getString(_customPathPrefKey);
      notifyListeners();
    } catch (e) {
      debugPrint('[LocaLLM/OnDevice] Failed loading preferences: $e');
    }
  }

  Future<void> selectPreset(String presetId) async {
    _activePresetId = presetId;
    _customModelPath = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activePresetPrefKey, presetId);
      await prefs.remove(_customPathPrefKey);
    } catch (e) {
      debugPrint('[LocaLLM/OnDevice] Failed saving preset: $e');
    }
  }

  /// Downloads (if remote `hf://` and not cached) and loads the selected GGUF model.
  Future<bool> loadSelectedModel({String? localFilePath}) async {
    if (_status == LocalModelStatus.downloading || _status == LocalModelStatus.loading) {
      return false;
    }

    await unload();
    _lastError = null;
    _downloadProgress = 0.0;

    final preset = activePreset;
    final useLocalFile = localFilePath != null && localFilePath.trim().isNotEmpty;
    final ModelSource source = useLocalFile
        ? ModelSource.path(localFilePath.trim())
        : ModelSource.parse(preset.hfUri);

    _status = useLocalFile ? LocalModelStatus.loading : LocalModelStatus.downloading;
    notifyListeners();

    try {
      final engine = await LlamaEngine.load(
        LlamaModel(source),
        params: LlamaCppModelParams(
          contextSize: preset.recommendedContext,
        ),
        onProgress: (progress) {
          final frac = progress.fraction;
          if (frac != null) {
            _downloadProgress = frac.clamp(0.0, 1.0);
            if (_downloadProgress >= 1.0 && _status == LocalModelStatus.downloading) {
              _status = LocalModelStatus.loading;
            }
            notifyListeners();
          }
        },
      );

      _engine = engine;
      _status = LocalModelStatus.ready;
      _downloadProgress = 1.0;
      if (useLocalFile) {
        _customModelPath = localFilePath.trim();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_customPathPrefKey, _customModelPath!);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      _status = LocalModelStatus.error;
      _engine = null;
      notifyListeners();
      debugPrint('[LocaLLM/OnDevice] Model load failed: $e');
      return false;
    }
  }

  /// Streams chat tokens from the loaded GGUF model and handles tool calls via [onExecuteTool].
  Stream<({String content, String reasoning, List<Map<String, dynamic>> executedTools, bool done})>
      generateWithTools({
    required String systemPrompt,
    required List<({String role, String content})> history,
    required String userMessage,
    required List<ToolDefinition> tools,
    required Future<String> Function(String name, Map<String, dynamic> args) onExecuteTool,
    int maxRounds = 2,
  }) async* {
    final engine = _engine;
    if (engine == null || !engine.isReady) {
      throw StateError('On-device GGUF model is not loaded.');
    }

    final messages = <LlamaChatMessage>[
      LlamaChatMessage.fromText(role: LlamaChatRole.system, text: systemPrompt),
    ];

    // Keep last 8 turns to fit comfortably inside small mobile context windows (2048–4096 tokens).
    final recent = history.length > 8 ? history.sublist(history.length - 8) : history;
    for (final msg in recent) {
      if (msg.content.trim().isEmpty) continue;
      messages.add(
        LlamaChatMessage.fromText(
          role: msg.role == 'assistant' ? LlamaChatRole.assistant : LlamaChatRole.user,
          text: msg.content,
        ),
      );
    }
    messages.add(LlamaChatMessage.fromText(role: LlamaChatRole.user, text: userMessage));

    final executedTools = <Map<String, dynamic>>[];

    for (int round = 0; round < maxRounds; round++) {
      final textBuf = StringBuffer();
      final thinkBuf = StringBuffer();
      final pendingCalls = <LlamaCompletionChunkToolCall>[];

      await for (final chunk in engine.create(
        messages,
        params: const GenerationParams(maxTokens: 512, temp: 0.4),
        tools: tools.isEmpty ? null : tools,
        toolChoice: tools.isEmpty ? ToolChoice.none : ToolChoice.auto,
        enableThinking: true,
      )) {
        if (chunk.text.isNotEmpty) {
          textBuf.write(chunk.text);
        }
        if (chunk.thinking.isNotEmpty) {
          thinkBuf.write(chunk.thinking);
        }
        if (chunk.toolCalls.isNotEmpty) {
          pendingCalls.addAll(chunk.toolCalls);
        }

        yield (
          content: textBuf.toString(),
          reasoning: thinkBuf.toString(),
          executedTools: List.from(executedTools),
          done: false,
        );
      }

      if (pendingCalls.isEmpty) {
        yield (
          content: textBuf.toString(),
          reasoning: thinkBuf.toString(),
          executedTools: List.from(executedTools),
          done: true,
        );
        return;
      }

      // Execute local tools requested by the small LM and feed results back cleanly
      final toolResultBuf = StringBuffer();
      for (final tc in pendingCalls) {
        final fn = tc.function;
        if (fn == null) continue;
        final name = fn.name ?? '';
        Map<String, dynamic> args = {};
        try {
          if ((fn.arguments ?? '').trim().isNotEmpty) {
            args = jsonDecode(fn.arguments!) as Map<String, dynamic>;
          }
        } catch (_) {}

        final result = await onExecuteTool(name, args);
        executedTools.add({'name': name, 'args': args, 'result': result});
        toolResultBuf.writeln('[TOOL RESULT: $name]\n$result\n');
      }

      messages.add(
        LlamaChatMessage.fromText(
          role: LlamaChatRole.assistant,
          text: textBuf.toString().isEmpty ? 'Executing local tool...' : textBuf.toString(),
        ),
      );
      messages.add(
        LlamaChatMessage.fromText(
          role: LlamaChatRole.user,
          text: '${toolResultBuf.toString().trim()}\nSummarize this clearly for the user.',
        ),
      );
    }
  }

  /// Generates a concise non-streaming reply for offline AI discussion rooms.
  Future<String> completeQuick(String systemPrompt, String userPrompt) async {
    final engine = _engine;
    if (engine == null || !engine.isReady) {
      throw StateError('On-device GGUF model is not loaded.');
    }
    final completion = await engine.complete(
      [
        LlamaChatMessage.fromText(role: LlamaChatRole.system, text: systemPrompt),
        LlamaChatMessage.fromText(role: LlamaChatRole.user, text: userPrompt),
      ],
      params: const GenerationParams(maxTokens: 320, temp: 0.5),
    );
    return completion.message.content.trim();
  }

  Future<void> unload() async {
    final existing = _engine;
    _engine = null;
    _status = LocalModelStatus.unloaded;
    _downloadProgress = 0.0;
    notifyListeners();
    if (existing != null) {
      try {
        await existing.dispose();
      } catch (e) {
        debugPrint('[LocaLLM/OnDevice] Dispose error: $e');
      }
    }
  }
}
