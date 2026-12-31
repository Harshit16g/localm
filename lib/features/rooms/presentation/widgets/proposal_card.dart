import 'package:flutter/material.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/room_message.dart';

class ProposalCard extends StatelessWidget {
  final RoomMessage message;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const ProposalCard({
    super.key,
    required this.message,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final bool isPending = message.proposalStatus == ProposalStatus.pending;
    final bool isApproved = message.proposalStatus == ProposalStatus.approved;
    final bool isRejected = message.proposalStatus == ProposalStatus.rejected;

    final Color accent = isApproved
        ? AppColors.success
        : isRejected
            ? AppColors.error
            : AppColors.amber;
    final String statusLabel = isApproved
        ? 'Approved'
        : isRejected
            ? 'Rejected'
            : 'Pending Review';
    final IconData statusIcon = isApproved
        ? Icons.check_circle_rounded
        : isRejected
            ? Icons.cancel_rounded
            : Icons.schedule_rounded;

    return AppSurfaceCard(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      color: AppColors.bgElevated,
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.amber, size: 17),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text(
                  'Proposed Thread Post',
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppStatusPill(label: statusLabel, color: accent, icon: statusIcon),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message.content,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(color: AppColors.error.withValues(alpha: 0.6)),
                    ),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: const Color(0xFF042F2E),
                    ),
                    child: const Text('Approve & Post'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
