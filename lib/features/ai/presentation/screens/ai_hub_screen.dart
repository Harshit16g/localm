import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/config/ai_gateway_config.dart';
import '../../../../core/services/cactus_service.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/local_llm_service.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../widgets/ai_settings_sheet.dart';
import 'ai_assistant_detail_screen.dart';
import 'ai_chat_screen.dart';

/// Main LocaLLM AI Hub showcasing all 6 specialized modules with vector icons,
/// live hybrid edge/cloud status, and quick access to unified AI chat & settings.
class AiHubScreen extends StatelessWidget {
  const AiHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'LocaLLM AI Hub',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Unified AI Chat',
                    icon: const Icon(Icons.forum_outlined, color: AppColors.textSecondary),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AiChatScreen()),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Edge & Gateway Settings',
                    icon: const Icon(Icons.tune_rounded, color: AppColors.emerald),
                    onPressed: () => AiSettingsSheet.show(context),
                  ),
                ],
              ),
            ),

            // Live hybrid routing status pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Builder(
                builder: (ctx) {
                  final connectivity = ctx.read<ConnectivityService>();
                  final localLlm = ctx.read<LocalLlmService>();
                  final cactus = ctx.read<CactusService>();
                  return AnimatedBuilder(
                    animation: Listenable.merge([connectivity, localLlm, cactus]),
                    builder: (context, _) {
                      final isCloud = connectivity.shouldAttemptCloud && connectivity.hasNetwork;
                      final statusColor = isCloud ? AppColors.amber : AppColors.emerald;
                      final statusText = isCloud
                          ? 'Vercel AI Gateway'
                          : (cactus.hasNeedleWeight
                              ? 'Cactus Needle 3 Edge'
                              : (localLlm.isReady
                                  ? 'GGUF: ${localLlm.activePreset.displayName}'
                                  : 'Offline SQLite Tools'));
                      final subText = connectivity.mode == InferenceMode.offlineLocal
                          ? 'Forced Offline'
                          : (connectivity.hasNetwork ? 'Auto Routing' : 'No Internet');
                      return AppStatusPill(
                        label: '$statusText · $subText',
                        color: statusColor,
                        icon: isCloud ? Icons.cloud_done_outlined : Icons.offline_bolt_rounded,
                        onTap: () => AiSettingsSheet.show(ctx),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                'Choose a specialized assistant for fast online or offline workflows.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Responsive 2-column (or wider tablet 3-column) card grid
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 720 ? 3 : 2;
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xs,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                      childAspectRatio: crossAxisCount == 3 ? 1.05 : 0.84,
                    ),
                    itemCount: AppModuleMeta.all.length,
                    itemBuilder: (context, index) {
                      final bot = AppModuleMeta.all[index];
                      return _BotModuleCard(bot: bot);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotModuleCard extends StatelessWidget {
  final AppModuleMeta bot;

  const _BotModuleCard({required this.bot});

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      borderColor: bot.color.withValues(alpha: 0.22),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AiAssistantDetailScreen(
              botId: bot.id,
              botName: bot.name,
              botEmoji: '',
              botColor: bot.color,
              initialTabIndex: 0,
            ),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppModuleIconBadge(icon: bot.icon, color: bot.color, size: 40),
              const Spacer(),
              Flexible(
                child: Text(
                  bot.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: bot.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            bot.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: Text(
              bot.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                side: BorderSide(color: bot.color.withValues(alpha: 0.35)),
                foregroundColor: AppColors.textSecondary,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AiAssistantDetailScreen(
                      botId: bot.id,
                      botName: bot.name,
                      botEmoji: '',
                      botColor: bot.color,
                      initialTabIndex: 1,
                    ),
                  ),
                );
              },
              icon: Icon(Icons.bar_chart_rounded, size: 15, color: bot.color),
              label: Text(
                bot.insightsLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
