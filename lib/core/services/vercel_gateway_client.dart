import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/ai_gateway_config.dart';

/// Streaming delta event emitted by [VercelGatewayClient.streamChatCompletion].
class GatewayStreamChunk {
  final String contentDelta;
  final String reasoningDelta;
  final String rawDelta;

  const GatewayStreamChunk({
    this.contentDelta = '',
    this.reasoningDelta = '',
    this.rawDelta = '',
  });
}

/// Discovered model summary from `GET https://ai-gateway.vercel.sh/v1/models`.
class GatewayRemoteModel {
  final String id;
  final String name;
  final int contextWindow;
  final List<String> tags;
  final String? inputPrice;
  final String? outputPrice;

  const GatewayRemoteModel({
    required this.id,
    required this.name,
    required this.contextWindow,
    this.tags = const [],
    this.inputPrice,
    this.outputPrice,
  });

  bool get isFree => inputPrice == '0' || inputPrice == '0.0' || inputPrice == '0.00';
}

/// Unified OpenAI-compatible HTTP client for Vercel AI Gateway (`https://ai-gateway.vercel.sh/v1`).
class VercelGatewayClient {
  static const String _selectedModelPrefKey = 'locallm_gateway_model';

  final http.Client Function()? _clientFactory;
  http.Client? _persistentClient;
  String? _cachedModelId;

  VercelGatewayClient({http.Client Function()? clientFactory})
      : _clientFactory = clientFactory;

  http.Client _acquireClient() {
    if (_clientFactory != null) return _clientFactory();
    return _persistentClient ??= http.Client();
  }

  void _releaseClient(http.Client client) {
    // Only close per-call injected clients (e.g., unit test mocks);
    // reuse the persistent keep-alive client to avoid repeated TLS handshakes.
    if (_clientFactory != null) {
      client.close();
    }
  }

  void dispose() {
    _persistentClient?.close();
    _persistentClient = null;
  }

  String get baseUrl => AiGatewayConfig.envBaseUrl;
  String get apiKey => AiGatewayConfig.envApiKey;
  bool get isConfigured => apiKey.isNotEmpty;

  /// Resolves the active Vercel AI Gateway model (`provider/model-name`).
  Future<String> getActiveModel() async {
    if (_cachedModelId != null && _cachedModelId!.isNotEmpty) {
      return _cachedModelId!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_selectedModelPrefKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _cachedModelId = saved.trim();
        return _cachedModelId!;
      }
    } catch (e) {
      debugPrint('[LocaLLM/Gateway] Failed reading saved model: $e');
    }
    _cachedModelId = AiGatewayConfig.envDefaultModel;
    return _cachedModelId!;
  }

  Future<void> setActiveModel(String modelId) async {
    final normalized = modelId.trim();
    if (normalized.isEmpty) return;
    _cachedModelId = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_selectedModelPrefKey, normalized);
    } catch (e) {
      debugPrint('[LocaLLM/Gateway] Failed persisting selected model: $e');
    }
  }

  /// Fetches live language models from Vercel AI Gateway (`GET /v1/models`, no auth required).
  Future<List<GatewayRemoteModel>> fetchAvailableLanguageModels({int limit = 40}) async {
    final client = _acquireClient();
    try {
      final response = await client
          .get(Uri.parse('$baseUrl/models'))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode} fetching gateway models');
      }
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final rawList = (payload['data'] as List?) ?? const [];
      final models = <GatewayRemoteModel>[];

      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        if (item['type'] != 'language') continue;
        final tags = ((item['tags'] as List?) ?? const []).map((e) => e.toString()).toList();
        if (!tags.contains('tool-use')) continue;
        final pricing = item['pricing'] as Map<String, dynamic>?;
        models.add(
          GatewayRemoteModel(
            id: item['id']?.toString() ?? '',
            name: item['name']?.toString() ?? item['id']?.toString() ?? '',
            contextWindow: (item['context_window'] as num?)?.toInt() ?? 0,
            tags: tags,
            inputPrice: pricing?['input']?.toString(),
            outputPrice: pricing?['output']?.toString(),
          ),
        );
      }

      models.sort((a, b) {
        if (a.isFree != b.isFree) return a.isFree ? -1 : 1;
        return a.id.compareTo(b.id);
      });
      return models.take(limit).toList();
    } finally {
      _releaseClient(client);
    }
  }

  /// Streams chat completions from Vercel AI Gateway (`POST /v1/chat/completions`).
  Stream<GatewayStreamChunk> streamChatCompletion({
    required List<Map<String, String>> messages,
    String? modelOverride,
    double? temperature,
    int? maxTokens,
  }) async* {
    if (!isConfigured) {
      throw StateError('AI_GATEWAY_API_KEY is not configured in .env');
    }

    final model = modelOverride ?? await getActiveModel();
    final bodyMap = <String, dynamic>{
      'model': model,
      'messages': messages,
      'stream': true,
    };
    if (temperature != null) bodyMap['temperature'] = temperature;
    if (maxTokens != null) bodyMap['max_tokens'] = maxTokens;

    for (int attempt = 0; attempt < 2; attempt++) {
      final client = _acquireClient();
      final request = http.Request('POST', Uri.parse('$baseUrl/chat/completions'));
      request.headers.addAll({
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
        'HTTP-Referer': 'https://github.com/Harshit16g/localm',
        'X-Title': 'LocaLLM',
      });
      request.body = jsonEncode(bodyMap);

      try {
        final streamedResponse = await client.send(request).timeout(const Duration(seconds: 30));
        if (streamedResponse.statusCode != 200) {
          final errorBody = await streamedResponse.stream.bytesToString();
          throw HttpGatewayException(streamedResponse.statusCode, errorBody);
        }

        final lines = streamedResponse.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());

        await for (final line in lines) {
          if (line.isEmpty || !line.startsWith('data: ')) continue;
          final payload = line.substring(6).trim();
          if (payload == '[DONE]') break;

          Map<String, dynamic> chunk;
          try {
            chunk = jsonDecode(payload) as Map<String, dynamic>;
          } catch (_) {
            continue;
          }

          final choices = chunk['choices'] as List?;
          if (choices == null || choices.isEmpty) continue;
          final delta = choices[0]['delta'] as Map?;
          if (delta == null) continue;

          final content = (delta['content'] as String?) ?? '';
          final reasoning = (delta['reasoning_content'] as String?) ??
              (delta['reasoning'] as String?) ??
              '';

          if (content.isNotEmpty || reasoning.isNotEmpty) {
            yield GatewayStreamChunk(
              contentDelta: content,
              reasoningDelta: reasoning,
              rawDelta: content,
            );
          }
        }
        return;
      } on HttpGatewayException {
        rethrow;
      } catch (_) {
        // Drop potentially stale Android keep-alive socket and retry once.
        if (_clientFactory == null) {
          _persistentClient?.close();
          _persistentClient = null;
        }
        if (attempt == 1) rethrow;
      } finally {
        _releaseClient(client);
      }
    }
  }

  /// Non-streaming chat completion for background tasks (e.g. room replies, room auto-renaming).
  Future<String> completeChat({
    required List<Map<String, String>> messages,
    String? modelOverride,
    double? temperature,
    int? maxTokens,
  }) async {
    if (!isConfigured) {
      throw StateError('AI_GATEWAY_API_KEY is not configured in .env');
    }

    final model = modelOverride ?? await getActiveModel();
    final client = _acquireClient();
    try {
      final bodyMap = <String, dynamic>{
        'model': model,
        'messages': messages,
        'stream': false,
      };
      if (temperature != null) bodyMap['temperature'] = temperature;
      if (maxTokens != null) bodyMap['max_tokens'] = maxTokens;

      final response = await client
          .post(
            Uri.parse('$baseUrl/chat/completions'),
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
              'HTTP-Referer': 'https://github.com/Harshit16g/localm',
              'X-Title': 'LocaLLM',
            },
            body: jsonEncode(bodyMap),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw HttpGatewayException(response.statusCode, response.body);
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = data['choices'] as List?;
      if (choices == null || choices.isEmpty) return '';
      final message = choices[0]['message'] as Map?;
      return (message?['content'] as String?)?.trim() ?? '';
    } finally {
      _releaseClient(client);
    }
  }
}

class HttpGatewayException implements Exception {
  final int statusCode;
  final String body;

  const HttpGatewayException(this.statusCode, this.body);

  @override
  String toString() => 'Vercel AI Gateway HTTP $statusCode: $body';
}
