import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_issue.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_escalations_screen.dart';

class MerchantEscalationPathBanner extends StatelessWidget {
  const MerchantEscalationPathBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            MotionIcon(Icons.alt_route, color: AppColors.info, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'مسار التصعيد: مشرف التجار ← المدير التنفيذي ← الأدمن (بقرار الرئيس فقط)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
}

class MerchantIssueCard extends StatelessWidget {
  final MerchantIssue issue;
  final bool overdue;
  final VoidCallback onTap;
  const MerchantIssueCard({super.key, 
    required this.issue,
    required this.overdue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = issueStatusColor(issue.status);
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      issue.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  MerchantIssuePill(label: issue.status.labelAr, color: color),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${issue.id} · ${issue.type.labelAr}'
                '${issue.merchantName.isEmpty ? '' : ' · ${issue.merchantName}'}',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  MerchantIssuePill(
                    label: issue.priority.labelAr,
                    color: issue.priority == MerchantIssuePriority.urgent
                        ? AppColors.dangerDark
                        : issue.priority == MerchantIssuePriority.high
                            ? AppColors.warningDark
                            : AppColors.textSecondary,
                  ),
                  if (overdue) ...[
                    const SizedBox(width: 6),
                    MerchantIssuePill(label: 'متأخرة', color: AppColors.dangerDark),
                  ],
                  const Spacer(),
                  Text(
                    formatIssueDate(issue.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MerchantIssuePill extends StatelessWidget {
  final String label;
  final Color color;
  const MerchantIssuePill({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class MerchantIssueDetails extends StatelessWidget {
  final MerchantIssue issue;
  final VoidCallback onStart;
  final VoidCallback onEscalate;
  final VoidCallback onClose;
  const MerchantIssueDetails({super.key, 
    required this.issue,
    required this.onStart,
    required this.onEscalate,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final canStart = issue.status == MerchantIssueStatus.open ||
        issue.status == MerchantIssueStatus.returned;
    final canClose = issue.isActive &&
        issue.status != MerchantIssueStatus.escalatedToHead;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              issue.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${issue.id} · ${issue.type.labelAr} · ${issue.status.labelAr}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            if (issue.merchantName.isNotEmpty || issue.merchantRef.isNotEmpty)
              Text('التاجر: ${issue.merchantName} ${issue.merchantRef}'.trim()),
            if (issue.details.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(issue.details),
            ],
            if (issue.escalationReason != null) ...[
              const SizedBox(height: 8),
              Text('سبب التصعيد: ${issue.escalationReason}'),
            ],
            const Divider(height: 28),
            const Text(
              'سجل المسار',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final note in issue.timeline.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MotionIcon(Icons.circle, size: 8, color: AppColors.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(note.text, style: const TextStyle(fontSize: 12)),
                          Text(
                            formatIssueDate(note.at),
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (canStart)
              OutlinedButton.icon(
                onPressed: onStart,
                icon: const MotionIcon(Icons.play_arrow),
                label: const Text('بدء المعالجة'),
              ),
            if (issue.canEscalateToHead)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.icon(
                  onPressed: onEscalate,
                  icon: const MotionIcon(Icons.arrow_upward),
                  label: const Text('تصعيد للمدير التنفيذي'),
                ),
              ),
            if (canClose)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(
                  onPressed: onClose,
                  child: const Text('إغلاق المشكلة'),
                ),
              ),
            if (issue.status == MerchantIssueStatus.escalatedToHead)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'بانتظار قرار المدير التنفيذي.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
