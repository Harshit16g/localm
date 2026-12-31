import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Parsed structured output returned by Cactus Needle 3 (`cactus_complete`).
class CactusNeedleResult {
  final List<({String name, Map<String, dynamic> args})> functionCalls;
  final String? reasoning;
  final double? confidence;
  final String? text;
  final double? prefillTps;
  final double? decodeTps;
  final double? peakRamMb;

  const CactusNeedleResult({
    this.functionCalls = const [],
    this.reasoning,
    this.confidence,
    this.text,
    this.prefillTps,
    this.decodeTps,
    this.peakRamMb,
  });

  bool get hasCalls => functionCalls.isNotEmpty;
}

/// Dart interface to the lazy, idle-unloading Cactus Compute Android JNI bridge
/// (`com.locallm.app/cactus`) supporting Needle 3, Whistle, and Mirage.
class CactusService extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel('com.locallm.app/cactus');

  bool _nativeLoaded = false;
  List<String> _loadedModels = const [];
  Map<String, bool> _availableWeights = const {
    'needle': false,
    'whistle': false,
    'mirage': false,
  };
  String? _lastError;

  bool get nativeLoaded => _nativeLoaded;
  List<String> get loadedModels => _loadedModels;
  Map<String, bool> get availableWeights => _availableWeights;
  String? get lastError => _lastError;
  bool get hasNeedleWeight => _availableWeights['needle'] == true;
  bool get hasWhistleWeight => _availableWeights['whistle'] == true;
  bool get hasMirageWeight => _availableWeights['mirage'] == true;

  /// Canonical JSON Schema tool declarations matching LocaLLM's SQLite/Supabase `AiTools`.
  static final String defaultToolsJson = jsonEncode([
    {
      'name': 'localbook_add_transaction',
      'description': 'Record farm or shop income/expense entry.',
      'parameters': {
        'type': 'object',
        'properties': {
          'amount': {'type': 'number'},
          'type': {'type': 'string', 'enum': ['income', 'expense']},
          'category': {'type': 'string'},
          'notes': {'type': 'string'},
        },
        'required': ['amount', 'type', 'category'],
      },
    },
    {
      'name': 'localbook_get_summary',
      'description': 'Calculate total income, expense, and net cash flow balance.',
      'parameters': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'krishibot_get_advice',
      'description': 'Look up crop disease, pest, fertilizer, or irrigation guidance.',
      'parameters': {
        'type': 'object',
        'properties': {
          'crop_name': {'type': 'string'},
          'topic': {'type': 'string'},
        },
      },
    },
    {
      'name': 'salesbuddy_log_sale',
      'description': 'Log a retail sale and decrement inventory stock.',
      'parameters': {
        'type': 'object',
        'properties': {
          'item_name': {'type': 'string'},
          'quantity': {'type': 'integer'},
          'price': {'type': 'number'},
        },
        'required': ['item_name', 'quantity'],
      },
    },
    {
      'name': 'salesbuddy_get_inventory',
      'description': 'List remaining inventory stock levels.',
      'parameters': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'salesbuddy_update_inventory',
      'description': 'Add stock quantity or update price for an inventory item.',
      'parameters': {
        'type': 'object',
        'properties': {
          'item_name': {'type': 'string'},
          'stock_quantity': {'type': 'integer'},
          'price_per_unit': {'type': 'number'},
        },
        'required': ['item_name', 'stock_quantity'],
      },
    },
    {
      'name': 'medguide_get_first_aid',
      'description': 'Fetch rural first-aid steps for symptoms or injury.',
      'parameters': {
        'type': 'object',
        'properties': {
          'symptoms': {'type': 'string'},
        },
        'required': ['symptoms'],
      },
    },
  ]);

  Future<void> refreshStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('status');
      if (raw == null) return;
      _nativeLoaded = raw['nativeLoaded'] == true;
      _loadedModels = ((raw['loadedModels'] as List?) ?? const []).map((e) => e.toString()).toList();
      final weights = raw['availableWeights'] as Map?;
      if (weights != null) {
        _availableWeights = weights.map((k, v) => MapEntry(k.toString(), v == true));
      }
      _lastError = null;
      notifyListeners();
    } on MissingPluginException {
      // Non-Android host (Linux/Web/unit tests) — stay silently unloaded.
    } catch (e) {
      _lastError = e.toString();
      debugPrint('[LocaLLM/Cactus] status error: $e');
    }
  }

  Future<CactusNeedleResult?> planToolCalls(
    String query, {
    String systemPrompt =
        'Extract exact tool calls for LocaLLM farming, ledger, inventory, and first-aid commands. Never invent numbers.',
    int maxTokens = 192,
  }) async {
    try {
      final rawJson = await _channel.invokeMethod<String>('completeNeedle', {
        'query': query,
        'maxTokens': maxTokens,
        'systemPrompt': systemPrompt,
        'toolsJson': defaultToolsJson,
      });
      if (rawJson == null || rawJson.trim().isEmpty) return null;
      final parsed = parseNeedleJson(rawJson);
      unawaitedStatusRefresh();
      return parsed;
    } on MissingPluginException {
      return null;
    } catch (e) {
      _lastError = e.toString();
      debugPrint('[LocaLLM/Cactus] completeNeedle error: $e');
      return null;
    }
  }

  Future<List<double>> embedText(String text) async {
    try {
      final res = await _channel.invokeListMethod<double>('embedText', {'text': text});
      unawaitedStatusRefresh();
      return res ?? const [];
    } catch (e) {
      debugPrint('[LocaLLM/Cactus] embedText error: $e');
      return const [];
    }
  }

  Future<Map<String, dynamic>?> transcribeAudio(
    List<double> pcmSamples, {
    String? language,
    List<String> keywords = const [],
    bool wordTimestamps = false,
  }) async {
    try {
      final rawJson = await _channel.invokeMethod<String>('transcribeWhistle', {
        'pcm': Float64List.fromList(pcmSamples),
        'language': language,
        'keywords': keywords.isEmpty ? null : keywords.join(','),
        'wordTimestamps': wordTimestamps,
      });
      unawaitedStatusRefresh();
      if (rawJson == null || rawJson.isEmpty) return null;
      return jsonDecode(rawJson) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[LocaLLM/Cactus] transcribeWhistle error: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> describeImage(
    Uint8List rgbBytes, {
    required int width,
    required int height,
    Map<String, dynamic>? options,
    String language = 'en',
    List<String> keywords = const [],
  }) async {
    try {
      final rawJson = await _channel.invokeMethod<String>('describeMirage', {
        'rgb': rgbBytes,
        'width': width,
        'height': height,
        'optionsJson': jsonEncode(options ?? const {}),
        'language': language,
        'keywords': keywords.isEmpty ? null : keywords.join(','),
      });
      unawaitedStatusRefresh();
      if (rawJson == null || rawJson.isEmpty) return null;
      return jsonDecode(rawJson) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[LocaLLM/Cactus] describeMirage error: $e');
      return null;
    }
  }

  Future<void> unload() async {
    try {
      await _channel.invokeMethod<bool>('unload');
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('[LocaLLM/Cactus] unload error: $e');
    }
    _loadedModels = const [];
    notifyListeners();
  }

  void unawaitedStatusRefresh() {
    refreshStatus();
  }

  /// Parses raw JSON returned by Needle 3 (`cactus_complete`) into typed [CactusNeedleResult].
  static CactusNeedleResult parseNeedleJson(String rawJson) {
    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    if (map.containsKey('error')) {
      return CactusNeedleResult(text: 'Cactus error: ${map['error']}');
    }

    final rawCalls = (map['function_calls'] as List?) ?? const [];
    final calls = <({String name, Map<String, dynamic> args})>[];
    for (final c in rawCalls) {
      if (c is Map) {
        final name = c['name']?.toString() ?? '';
        final rawArgs = c['arguments'];
        final args = rawArgs is Map
            ? rawArgs.map((k, v) => MapEntry(k.toString(), v))
            : <String, dynamic>{};
        if (name.isNotEmpty) {
          calls.add((name: name, args: args));
        }
      }
    }

    return CactusNeedleResult(
      functionCalls: calls,
      reasoning: map['reasoning']?.toString(),
      confidence: (map['confidence'] as num?)?.toDouble(),
      text: map['text']?.toString(),
      prefillTps: (map['prefill_tps'] as num?)?.toDouble(),
      decodeTps: (map['decode_tps'] as num?)?.toDouble(),
      peakRamMb: (map['peak_ram_mb'] as num?)?.toDouble(),
    );
  }
}
