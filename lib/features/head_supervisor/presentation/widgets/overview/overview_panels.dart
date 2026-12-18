import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_load_state.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_overview_cubit.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/boss_formatters.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_cards.dart';

/// Latest critical operations from `orders-and-disputes` (loading/error/empty
/// states).
class HeadOverviewPendingWorkPanel extends StatelessWidget {
  final BossOverviewState state;
  final VoidCallback onRetry;
  final ValueChanged<BossDecisionItem> onOpen;

  const HeadOverviewPendingWorkPanel({super.key, 
    required this.state,
    required this.onRetry,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: switch (state) {
        BossLoading() => const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Center(child: CircularProgressIndicator()),
          ),
        BossLoadFailure(:final message) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              TextButton(
                onPressed: onRetry,
                child: Text(headSupervisorText(context,
                    arabic: 'إعادة المحاولة', english: 'Retry')),
              ),
            ]),
          ),
        BossLoaded(:final data) when data.latestItems.isEmpty => Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(children: [
              MotionIcon(Icons.task_alt_rounded,
                  size: 28, color: AppColors.success),
              const SizedBox(height: 8),
              Text(
                  headSupervisorText(context,
                      arabic: data.failedSources > 0
                          ? 'لا توجد عناصر معلقة فيما تم تحميله، وتعذر تحميل بعض الأقسام.'
                          : 'مفيش حاجة مستنية قرارك.',
                      english: data.failedSources > 0
                          ? 'Nothing pending in what loaded; some departments failed to load.'
                          : 'No escalations or complaints are waiting for you.'),
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            ]),
          ),
        BossLoaded(:final data) => Column(children: [
            for (var i = 0; i < data.latestItems.length; i++) ...[
              if (i > 0) Divider(height: 1, color: AppColors.cardBorder),
              HeadOverviewPendingDecisionRow(
                item: data.latestItems[i],
                onTap: () => onOpen(data.latestItems[i]),
              ),
            ],
            if (data.pendingDecisions > data.latestItems.length ||
                data.failedSources > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                    data.failedSources > 0
                        ? headSupervisorText(context,
                            arabic: 'تعذر تحميل بعض الأقسام — اسحب للتحديث.',
                            english: 'Some departments failed to load — pull to refresh.')
                        : headSupervisorText(context,
                            arabic: '+${data.pendingDecisions - data.latestItems.length} عنصر آخر في "كل الطلبات" و"الشكاوى"',
                            english: '+${data.pendingDecisions - data.latestItems.length} more in requests and complaints'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ),
          ]),
      },
    );
  }
}

class HeadOverviewPendingDecisionRow extends StatelessWidget {
  final BossDecisionItem item;
  final VoidCallback onTap;

  const HeadOverviewPendingDecisionRow({super.key, required this.item, required this.onTap});

  (Color, IconData, String, String) get _look => switch (item.kind) {
        BossDecisionKind.serviceRequest => (
            AppColors.warning,
            Icons.home_repair_service_outlined,
            'طلب خدمة مُحال',
            'Escalated service request',
          ),
        BossDecisionKind.provider => (
            AppColors.danger,
            Icons.engineering_outlined,
            'مقدم خدمة مرفوع',
            'Escalated provider',
          ),
        BossDecisionKind.usedComplaint => (
            AppColors.info,
            Icons.inventory_2_outlined,
            'شكوى مستعمل مصعّدة',
            'Escalated used-item complaint',
          ),
        BossDecisionKind.supervisorEscalation => (
            AppColors.warningDark,
            Icons.trending_up,
            'تصعيد من مشرف',
            'Supervisor escalation',
          ),
        BossDecisionKind.merchantComplaint => (
            AppColors.primaryDark,
            Icons.report_gmailerrorred_outlined,
            'شكوى مفتوحة',
            'Open complaint',
          ),
        BossDecisionKind.operation => (
            AppColors.dangerDark,
            Icons.assignment_late_outlined,
            'عملية حرجة',
            'Critical operation',
          ),
        BossDecisionKind.courier => (
            AppColors.info,
            Icons.two_wheeler_outlined,
            'مناديب بدون مشرف',
            'Couriers without a supervisor',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (tint, icon, kindAr, kindEn) = _look;
    final subtitle = [
      headSupervisorText(context, arabic: kindAr, english: kindEn),
      if (item.subtitle.isNotEmpty) item.subtitle,
      if (item.createdAt != null) bossElapsed(context, item.createdAt),
    ].join(' • ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: MotionIcon(icon, size: 18, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MotionIcon(Icons.chevron_right_rounded,
              size: 20, color: AppColors.textMuted),
        ]),
      ),
    );
  }
}

class HeadOverviewSupervisorStrip extends StatelessWidget {
  final List<HeadSupervisorRecord> supervisors;
  final VoidCallback onShowAll;
  const HeadOverviewSupervisorStrip({super.key, required this.supervisors, required this.onShowAll});

  @override
  Widget build(BuildContext context) {
    final visibleSupervisors = supervisors.take(4).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HeadOverviewSectionTitle(
          title: headSupervisorText(context,
              arabic: 'فريق الإشراف', english: 'Supervision team'),
          action: headSupervisorText(context,
              arabic: 'عرض الكل', english: 'View all'),
          onAction: onShowAll,
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final supervisor in visibleSupervisors)
              Container(
                width: 190,
                margin: const EdgeInsetsDirectional.only(end: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: supervisor.color,
                    child: Text(supervisor.avatar,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(supervisor.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
                        Text(
                            supervisor.department
                                .replaceFirst('قسم ', 'مشرف '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
