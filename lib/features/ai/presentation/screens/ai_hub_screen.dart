import 'package:flutter/material.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../widgets/ai_settings_sheet.dart';
import 'ai_assistant_detail_screen.dart';
import 'ai_chat_screen.dart';

/// Clean, consumer-grade LocaLLM AI Hub showcasing all 6 specialized assistants
/// without internal routing pills, truncated tags, or heavy nested buttons.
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
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Hub',
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pick an assistant to get started',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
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
                    tooltip: 'AI Settings',
                    icon: const Icon(Icons.tune_rounded, color: AppColors.textSecondary),
                    onPressed: () => AiSettingsSheet.show(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Responsive 2-column (or wider tablet 3-column) grid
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
                      childAspectRatio: crossAxisCount == 3 ? 1.15 : 0.96,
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
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: AppColors.borderSubtle,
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
          AppModuleIconBadge(icon: bot.icon, color: bot.color, size: 42),
          const SizedBox(height: AppSpacing.md),
          Text(
            bot.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              bot.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: AppColors.textMuted,
                height: 1.35,
              ),
            ),
          ),
          const Divider(color: AppColors.borderSubtle, height: AppSpacing.lg),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () {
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
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      bot.insightsLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: bot.color,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: bot.color,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
