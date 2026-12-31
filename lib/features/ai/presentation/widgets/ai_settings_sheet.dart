import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/ai_gateway_config.dart';
import '../../../../core/local_db/local_database.dart';
import '../../../../core/services/cactus_service.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/local_llm_service.dart';
import '../../../../core/services/vercel_gateway_client.dart';
import '../../../../core/theme/app_tokens.dart';

/// Bottom-sheet control center for managing LocaLLM's hybrid inference stack:
/// - Routing policy (`Auto`, `Cloud Only`, `Offline On-Device`)
/// - Vercel AI Gateway model selection & live model catalog refresh
/// - On-device GGUF small LM downloads & load/unload via `llamadart`
/// - SQLite offline queue sync status
class AiSettingsSheet extends StatefulWidget {
  const AiSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => const AiSettingsSheet(),
    );
  }

  @override
  State<AiSettingsSheet> createState() => _AiSettingsSheetState();
}

class _AiSettingsSheetState extends State<AiSettingsSheet> {
  String _selectedCloudModel = AiGatewayConfig.defaultModel;
  List<GatewayRemoteModel> _liveModels = const [];
  bool _loadingLiveModels = false;
  int _pendingSyncCount = 0;
  bool _syncing = false;
  final TextEditingController _customPathController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  @override
  void dispose() {
    _customPathController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    final gateway = context.read<VercelGatewayClient>();
    final active = await gateway.getActiveModel();
    int pending = 0;
    try {
      pending = await LocalDatabase.instance.getPendingSyncCount();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _selectedCloudModel = active;
      _pendingSyncCount = pending;
    });
  }

  Future<void> _fetchLiveGatewayModels() async {
    setState(() => _loadingLiveModels = true);
    try {
      final gateway = context.read<VercelGatewayClient>();
      final models = await gateway.fetchAvailableLanguageModels(limit: 25);
      if (!mounted) return;
      setState(() => _liveModels = models);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green[800],
          content: Text('Loaded ${models.length} tool-capable models from Vercel AI Gateway.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('Failed loading gateway catalog: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingLiveModels = false);
    }
  }

  Future<void> _syncOfflineRecords() async {
    setState(() => _syncing = true);
    try {
      final count = await LocalDatabase.instance.syncPendingToSupabase(
        Supabase.instance.client,
      );
      final remaining = await LocalDatabase.instance.getPendingSyncCount();
      if (!mounted) return;
      setState(() => _pendingSyncCount = remaining);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green[800],
          content: Text('Synced $count offline record(s) to Supabase. Remaining: $remaining'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: Colors.redAccent, content: Text('Sync failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectivity = context.read<ConnectivityService>();
    final localLlm = context.read<LocalLlmService>();
    final cactus = context.read<CactusService>();
    final gateway = context.read<VercelGatewayClient>();

    return AnimatedBuilder(
      animation: Listenable.merge([connectivity, localLlm, cactus]),
      builder: (context, _) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.84,
          maxChildSize: 0.94,
          minChildSize: 0.5,
          builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.memory_rounded, color: AppColors.emerald, size: 22),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Edge & Gateway Settings',
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    _statusBadge(
                      connectivity.hasNetwork ? 'Online' : 'Offline',
                      connectivity.hasNetwork ? AppColors.success : AppColors.amber,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 1. Inference Routing Mode
                _sectionTitle('Inference Mode'),
                const SizedBox(height: 8),
                SegmentedButton<InferenceMode>(
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return Colors.amber[800]!.withValues(alpha: 0.35);
                      }
                      return Colors.white.withValues(alpha: 0.04);
                    }),
                    foregroundColor: const WidgetStatePropertyAll(Colors.white),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: InferenceMode.auto,
                      label: Text('Auto', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.sync_alt, size: 16),
                    ),
                    ButtonSegment(
                      value: InferenceMode.cloudOnly,
                      label: Text('Vercel Cloud', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.cloud_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: InferenceMode.offlineLocal,
                      label: Text('Offline Edge', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.offline_bolt_outlined, size: 16),
                    ),
                  ],
                  selected: {connectivity.mode},
                  onSelectionChanged: (val) {
                    connectivity.setInferenceMode(val.first);
                  },
                ),

                const SizedBox(height: 20),

                // 2. Offline Sync Status
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.storage_rounded, color: Colors.amber, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Offline SQLite Queue',
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              '$_pendingSyncCount record(s) waiting for Supabase sync',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _syncing ? null : _syncOfflineRecords,
                        child: _syncing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Sync Now', style: TextStyle(color: Colors.amber)),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 3. Vercel AI Gateway Model Selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sectionTitle('Vercel AI Gateway Model'),
                    TextButton.icon(
                      onPressed: _loadingLiveModels ? null : _fetchLiveGatewayModels,
                      icon: _loadingLiveModels
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 15, color: Colors.amber),
                      label: const Text('Check Live Models',
                          style: TextStyle(fontSize: 12, color: Colors.amber)),
                    ),
                  ],
                ),
                if (!gateway.isConfigured)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Note: AI_GATEWAY_API_KEY is not set in .env — cloud mode will auto-fallback to offline edge.',
                      style: TextStyle(color: Colors.orangeAccent, fontSize: 11.5),
                    ),
                  ),
                ...AiGatewayConfig.cloudModels.map((preset) {
                  final selected = _selectedCloudModel == preset.id;
                  return _modelTile(
                    title: '${preset.displayName} (${preset.pricingSummary})',
                    subtitle: '${preset.id} · ${preset.description}',
                    selected: selected,
                    accent: preset.isFreeTier ? Colors.greenAccent : Colors.amber,
                    onTap: () async {
                      await gateway.setActiveModel(preset.id);
                      if (mounted) setState(() => _selectedCloudModel = preset.id);
                    },
                  );
                }),
                if (_liveModels.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _sectionTitle('Live Gateway Catalog (${_liveModels.length})'),
                  const SizedBox(height: 6),
                  ..._liveModels.map((m) {
                    final selected = _selectedCloudModel == m.id;
                    return _modelTile(
                      title: '${m.name}${m.isFree ? " (FREE)" : ""}',
                      subtitle: '${m.id} · ctx ${m.contextWindow}',
                      selected: selected,
                      accent: m.isFree ? Colors.greenAccent : Colors.blueAccent,
                      onTap: () async {
                        await gateway.setActiveModel(m.id);
                        if (mounted) setState(() => _selectedCloudModel = m.id);
                      },
                    );
                  }),
                ],

                const SizedBox(height: 22),

                // 4. Cactus Ultra-Light Edge Suite (Needle 3, Whistle, Mirage)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sectionTitle('Cactus Edge Suite (74 MB Total)'),
                    _statusBadge(
                      cactus.loadedModels.isEmpty ? 'IDLE (0 MB)' : 'ACTIVE',
                      cactus.loadedModels.isEmpty ? Colors.white38 : Colors.greenAccent,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Needle 3 (Tool Calls): ${cactus.hasNeedleWeight ? "Ready" : "Not found"}  ·  '
                        'Whistle (ASR): ${cactus.hasWhistleWeight ? "Ready" : "Not found"}  ·  '
                        'Mirage (OCR/VLM): ${cactus.hasMirageWeight ? "Ready" : "Not found"}',
                        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Auto-unloads after 75s idle and on low memory. Place .cact weights in /sdcard/cactus/.',
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                      if (cactus.loadedModels.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => cactus.unload(),
                            icon: const Icon(Icons.cleaning_services_outlined, size: 15, color: Colors.orangeAccent),
                            label: const Text('Release RAM', style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 5. On-Device GGUF Small LM (llamadart)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sectionTitle('On-Device Small LM (Offline GGUF)'),
                    _statusBadge(
                      localLlm.status.name.toUpperCase(),
                      localLlm.isReady ? Colors.green : Colors.white38,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (localLlm.status == LocalModelStatus.downloading ||
                    localLlm.status == LocalModelStatus.loading) ...[
                  LinearProgressIndicator(
                    value: localLlm.status == LocalModelStatus.loading
                        ? null
                        : localLlm.downloadProgress,
                    color: Colors.greenAccent,
                    backgroundColor: Colors.white12,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    localLlm.status == LocalModelStatus.downloading
                        ? 'Downloading GGUF weights: ${(localLlm.downloadProgress * 100).toStringAsFixed(0)}%'
                        : 'Initializing llama.cpp runtime...',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                ],
                if (localLlm.lastError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Local engine notice: ${localLlm.lastError}',
                      style: const TextStyle(color: Colors.redAccent, fontSize: 11.5),
                    ),
                  ),

                ...AiGatewayConfig.localModels.map((preset) {
                  final selected = localLlm.activePresetId == preset.id;
                  return _modelTile(
                    title: '${preset.displayName} (${preset.sizeMb.toStringAsFixed(0)} MB)',
                    subtitle: preset.description,
                    selected: selected,
                    accent: Colors.greenAccent,
                    onTap: () => localLlm.selectPreset(preset.id),
                  );
                }),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: (localLlm.status == LocalModelStatus.downloading ||
                                localLlm.status == LocalModelStatus.loading)
                            ? null
                            : () => localLlm.loadSelectedModel(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green[700],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.download_for_offline_outlined, size: 18),
                        label: Text(
                          localLlm.isReady ? 'Reload Selected GGUF' : 'Download & Load GGUF',
                          style: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    if (localLlm.isReady) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () => localLlm.unload(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        ),
                        child: const Text('Unload'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _customPathController,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: 'Optional: local .gguf file path (e.g. /sdcard/models/model.gguf)',
                    hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.03),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.folder_open, color: Colors.amber),
                      onPressed: () {
                        final path = _customPathController.text.trim();
                        if (path.isNotEmpty) {
                          localLlm.loadSelectedModel(localFilePath: path);
                        }
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Outfit',
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: Colors.white70,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _statusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _modelTile({
    required String title,
    required String subtitle,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? accent : Colors.white38,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
