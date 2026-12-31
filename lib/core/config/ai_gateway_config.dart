import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Inference routing policy for LocaLLM's hybrid cloud + edge architecture.
enum InferenceMode {
  /// Use Vercel AI Gateway when online; automatically fall back to on-device Small LM when offline.
  auto,

  /// Always route through Vercel AI Gateway (requires internet).
  cloudOnly,

  /// Strictly run on-device via llamadart GGUF + local SQLite (zero internet usage).
  offlineLocal,
}

/// Curated model preset verified against https://ai-gateway.vercel.sh/v1/models.
class AiGatewayModelPreset {
  final String id;
  final String displayName;
  final String provider;
  final String description;
  final String pricingSummary;
  final int contextWindow;
  final bool supportsToolUse;
  final bool isFreeTier;

  const AiGatewayModelPreset({
    required this.id,
    required this.displayName,
    required this.provider,
    required this.description,
    required this.pricingSummary,
    required this.contextWindow,
    this.supportsToolUse = true,
    this.isFreeTier = false,
  });
}

/// Curated on-device GGUF small language model preset verified on HuggingFace.
class LocalLlmModelPreset {
  final String id;
  final String displayName;
  final String hfUri;
  final String fileName;
  final double sizeMb;
  final String description;
  final int recommendedContext;

  const LocalLlmModelPreset({
    required this.id,
    required this.displayName,
    required this.hfUri,
    required this.fileName,
    required this.sizeMb,
    required this.description,
    this.recommendedContext = 2048,
  });
}

/// Centralized configuration and curated model catalogs for LocaLLM.
class AiGatewayConfig {
  static const String defaultBaseUrl = 'https://ai-gateway.vercel.sh/v1';
  static const String defaultModel = 'google/gemini-2.5-flash-lite';
  static const String defaultLocalModelId = 'smollm2-360m';

  static String get envBaseUrl {
    final val = dotenv.maybeGet('AI_GATEWAY_BASE_URL')?.trim();
    if (val == null || val.isEmpty) return defaultBaseUrl;
    return val.endsWith('/') ? val.substring(0, val.length - 1) : val;
  }

  static String get envApiKey {
    final primary = dotenv.maybeGet('AI_GATEWAY_API_KEY')?.trim();
    if (primary != null && primary.isNotEmpty) return primary;
    final secondary = dotenv.maybeGet('VERCEL_AI_GATEWAY_API_KEY')?.trim();
    if (secondary != null && secondary.isNotEmpty) return secondary;
    return '';
  }

  static String get envDefaultModel {
    final val = dotenv.maybeGet('AI_GATEWAY_MODEL')?.trim();
    return (val != null && val.isNotEmpty) ? val : defaultModel;
  }

  /// Verified models available on Vercel AI Gateway (`https://ai-gateway.vercel.sh/v1/models`).
  static const List<AiGatewayModelPreset> cloudModels = [
    AiGatewayModelPreset(
      id: 'google/gemini-2.5-flash-lite',
      displayName: 'Gemini 2.5 Flash Lite',
      provider: 'Google',
      description: 'Fast, multilingual (Hindi & regional), tool-use ready, 1M context.',
      pricingSummary: r'$0.10 / $0.40 per 1M',
      contextWindow: 1048576,
    ),
    AiGatewayModelPreset(
      id: 'alibaba/qwen3.7-flash',
      displayName: 'Qwen 3.7 Flash',
      provider: 'Alibaba',
      description: 'Ultra-low-cost reasoning and structured tool calling.',
      pricingSummary: r'$0.03 / $0.13 per 1M',
      contextWindow: 991000,
    ),
    AiGatewayModelPreset(
      id: 'openai/gpt-5-nano',
      displayName: 'GPT-5 Nano',
      provider: 'OpenAI',
      description: 'Low-latency OpenAI reasoning & tool execution.',
      pricingSummary: r'$0.05 / $0.40 per 1M',
      contextWindow: 400000,
    ),
    AiGatewayModelPreset(
      id: 'openai/gpt-4o-mini',
      displayName: 'GPT-4o Mini',
      provider: 'OpenAI',
      description: 'Reliable general-purpose assistant with fast tool use.',
      pricingSummary: r'$0.15 / $0.60 per 1M',
      contextWindow: 128000,
    ),
    AiGatewayModelPreset(
      id: 'meta/llama-3.1-8b',
      displayName: 'Llama 3.1 8B',
      provider: 'Meta',
      description: 'Open-weights 8B model with low-latency inference.',
      pricingSummary: r'$0.22 / $0.22 per 1M',
      contextWindow: 128000,
    ),
    AiGatewayModelPreset(
      id: 'meta/llama-4-scout',
      displayName: 'Llama 4 Scout',
      provider: 'Meta',
      description: 'Multimodal open-weights model with structured output.',
      pricingSummary: r'$0.17 / $0.66 per 1M',
      contextWindow: 128000,
    ),
    AiGatewayModelPreset(
      id: 'nvidia/nemotron-3.5-lightning-free',
      displayName: 'Nemotron 3.5 Lightning (Free)',
      provider: 'NVIDIA',
      description: 'Zero-cost reasoning & tool-use tier on Vercel AI Gateway.',
      pricingSummary: 'Free Tier',
      contextWindow: 1000000,
      isFreeTier: true,
    ),
  ];

  /// Compact quantized GGUF models verified on HuggingFace for on-device offline execution.
  static const List<LocalLlmModelPreset> localModels = [
    LocalLlmModelPreset(
      id: 'smollm2-135m',
      displayName: 'SmolLM2 135M Instruct',
      hfUri: 'hf://unsloth/SmolLM2-135M-Instruct-GGUF/SmolLM2-135M-Instruct-Q4_K_M.gguf',
      fileName: 'SmolLM2-135M-Instruct-Q4_K_M.gguf',
      sizeMb: 100.6,
      description: 'Ultra-compact (~101 MB) for budget phones; fast offline triage.',
      recommendedContext: 2048,
    ),
    LocalLlmModelPreset(
      id: 'smollm2-360m',
      displayName: 'SmolLM2 360M Instruct',
      hfUri: 'hf://unsloth/SmolLM2-360M-Instruct-GGUF/SmolLM2-360M-Instruct-Q4_K_M.gguf',
      fileName: 'SmolLM2-360M-Instruct-Q4_K_M.gguf',
      sizeMb: 258.1,
      description: 'Recommended balance (~258 MB) of speed and offline instruction accuracy.',
      recommendedContext: 2048,
    ),
    LocalLlmModelPreset(
      id: 'qwen3-0.6b',
      displayName: 'Qwen3 0.6B',
      hfUri: 'hf://unsloth/Qwen3-0.6B-GGUF/Qwen3-0.6B-Q4_K_M.gguf',
      fileName: 'Qwen3-0.6B-Q4_K_M.gguf',
      sizeMb: 378.3,
      description: 'Strong offline reasoning & structured tool calling (~378 MB).',
      recommendedContext: 4096,
    ),
    LocalLlmModelPreset(
      id: 'qwen2.5-0.5b',
      displayName: 'Qwen2.5 0.5B Instruct',
      hfUri: 'hf://Qwen/Qwen2.5-0.5B-Instruct-GGUF/qwen2.5-0.5b-instruct-q4_k_m.gguf',
      fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
      sizeMb: 468.6,
      description: 'Multilingual instruction model with strong Hindi & regional support (~469 MB).',
      recommendedContext: 4096,
    ),
  ];

  static LocalLlmModelPreset localPresetById(String id) {
    return localModels.firstWhere(
      (m) => m.id == id,
      orElse: () => localModels[1], // smollm2-360m
    );
  }
}
