import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class HeadSupervisorCard extends StatelessWidget {
  final HeadSupervisorRecord supervisor;
  final VoidCallback onComment;
  final VoidCallback onFullRecord;
  final VoidCallback onPermissions;
  final VoidCallback onDelete;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  /// نقل المشرف لمدير حركة تاني (null = مش متاح، زي مدير الحركة نفسه).
  final VoidCallback? onTransfer;

  const HeadSupervisorCard({super.key, 
    this.onTransfer,
    required this.supervisor,
    required this.onComment,
    required this.onFullRecord,
    required this.onPermissions,
    required this.onDelete,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final statusLabel = supervisor.deletionPending
        ? headSupervisorText(context,
            arabic: 'طلب الحذف قيد المراجعة',
            english: 'Deletion request under review')
        : supervisor.suspended
            ? headSupervisorText(context,
                arabic: 'معلق مؤقتاً', english: 'Temporarily suspended')
            : headSupervisorText(context,
                arabic: 'نشط ميدانياً', english: 'Active in field');
    final department = switch (supervisor.department) {
      'قسم التجار والمتاجر المعتمدة' => headSupervisorText(context,
          arabic: supervisor.department,
          english: 'Merchants and approved stores'),
      'قسم المنتجات الجديدة' || 'قسم المنتجات' => headSupervisorText(context,
          arabic: 'قسم المنتجات', english: 'Products'),
      'قسم وصلني' => headSupervisorText(context, arabic: supervisor.department, english: 'Wasalny'),
      'قسم المستعمل وخدمة وصلي' => headSupervisorText(context,
          arabic: supervisor.department, english: 'Used goods and Wasalny'),
      'قسم طلبات الخدمات الميدانية والصيانة' => headSupervisorText(context,
          arabic: supervisor.department,
          english: 'Field services and maintenance'),
      'قسم المناديب' => headSupervisorText(context, arabic: supervisor.department, english: 'Couriers'),
      'فريق الدعم' => headSupervisorText(context, arabic: supervisor.department, english: 'Support team'),
      'مدير الحركة' => headSupervisorText(context, arabic: supervisor.department, english: 'Traffic manager'),
      'قسم المالية' => headSupervisorText(context, arabic: supervisor.department, english: 'Finance'),
      _ => supervisor.department,
    };
    final managerKind = headManagerKindLabel(context, supervisor.managerKind);
    final tagBg = supervisor.deletionPending
        ? AppColors.dangerLight
        : supervisor.suspended
            ? AppColors.warningLight
            : AppColors.successLight;
    final tagColor = supervisor.deletionPending
        ? AppColors.dangerDark
        : supervisor.suspended
            ? AppColors.warningDark
            : AppColors.successDark;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: supervisor.color,
                child: Text(supervisor.avatar,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(supervisor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text('${supervisor.id} • ${managerKind.isEmpty ? department : managerKind}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => _showActions(context),
                icon: const MotionIcon(Icons.more_vert, size: 20),
                visualDensity: VisualDensity.compact,
                tooltip: headSupervisorText(context,
                    arabic: 'إجراءات', english: 'Actions'),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: tagBg, borderRadius: BorderRadius.circular(10)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  MotionIcon(Icons.circle, size: 7, color: tagColor),
                  const SizedBox(width: 5),
                  Text(statusLabel,
                      style: TextStyle(
                          fontSize: 11,
                          color: tagColor,
                          fontWeight: FontWeight.w700)),
                ]),
              ),
              if (managerKind.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(child: HeadManagerKindBadge(supervisor.managerKind)),
              ],
            ]),
            const SizedBox(height: 10),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                MotionIcon(Icons.location_on_outlined,
                    size: 17, color: AppColors.infoDark),
                const SizedBox(width: 7),
                // كل محافظات المشرف (أكتر من 3: شارة «نطاق واسع»)، والمدن بالتفصيل في صفحته.
                Expanded(
                  child: SupervisorAreasSummary(
                    supervisor.areasText,
                    fallback: supervisor.scopeText.isEmpty
                        ? headSupervisorText(context,
                            arabic: 'النطاق مش متحدد', english: 'No scope set')
                        : supervisor.scopeText,
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
            if (supervisor.metric.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  MotionIcon(Icons.insights_outlined,
                      size: 17, color: AppColors.infoDark),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                        [
                          supervisor.metric,
                          if (supervisor.score.isNotEmpty) supervisor.score,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
            if ((supervisor.accountId == 'products' ||
                    supervisor.accountId == 'wasalny') &&
                (!supervisor.reviewAds || !supervisor.hideAds)) ...[
              const SizedBox(height: 8),
              Text(
                  headSupervisorText(context,
                      arabic: [
                        if (!supervisor.reviewAds) 'مراجعة الإعلانات موقوفة',
                        if (!supervisor.hideAds) 'إخفاء الإعلانات موقوف',
                      ].join(' • '),
                      english: [
                        if (!supervisor.reviewAds) 'Ad review disabled',
                        if (!supervisor.hideAds) 'Ad hiding disabled',
                      ].join(' • ')),
                  style: TextStyle(
                      fontSize: 12, color: AppColors.warningDark)),
            ],
            if (supervisor.deletionPending) ...[
              const SizedBox(height: 8),
              Text(
                  headSupervisorText(context,
                      arabic:
                          'طلب ${supervisor.deletionRequestId} • ${supervisor.deletionReason}',
                      english:
                          'Request ${supervisor.deletionRequestId} • ${supervisor.deletionReason}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, height: 1.4, color: AppColors.dangerDark)),
            ],
            if (supervisor.suspended &&
                supervisor.suspensionReason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                  headSupervisorText(context,
                      arabic:
                          'تعليق ${supervisor.suspensionDuration} • ${supervisor.suspensionReason}',
                      english:
                          'Suspended ${supervisor.suspensionDuration} • ${supervisor.suspensionReason}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, height: 1.4, color: AppColors.warningDark)),
            ],
            const SizedBox(height: 12),
            // الضغط على الكارت بيفتح السجل الكامل؛ المراسلة والحذف في قايمة ⋮.
            Row(children: [
              Expanded(
                  child: _ActionButton(
                      label: headSupervisorText(context,
                          arabic: 'الصلاحيات', english: 'Access'),
                      icon: Icons.key_outlined,
                      onTap: onPermissions)),
              const SizedBox(width: 6),
              Expanded(
                  child: _ActionButton(
                      label: supervisor.suspended
                          ? headSupervisorText(context,
                              arabic: 'تفعيل', english: 'Reactivate')
                          : headSupervisorText(context,
                              arabic: 'تعليق', english: 'Suspend'),
                      icon: supervisor.suspended
                          ? Icons.play_circle_outline
                          : Icons.pause_circle_outline,
                      onTap: onToggle,
                      dark: supervisor.suspended)),
            ]),
          ],
        ),
      ),
    );
  }

  void _showActions(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const MotionIcon(Icons.chat_bubble_outline), title: Text(headSupervisorText(context, arabic: 'مراسلة المشرف', english: 'Message supervisor')), onTap: () { Navigator.pop(context); onComment(); }),
          ListTile(leading: const MotionIcon(Icons.assignment_outlined), title: Text(headSupervisorText(context, arabic: 'عرض السجل الكامل', english: 'View full record')), onTap: () { Navigator.pop(context); onFullRecord(); }),
          if (onTransfer != null)
            ListTile(leading: const MotionIcon(Icons.swap_horiz), title: Text(headSupervisorText(context, arabic: 'نقل لمدير حركة تاني', english: 'Move to another traffic manager')), onTap: () { Navigator.pop(context); onTransfer!(); }),
          ListTile(
              leading: MotionIcon(Icons.delete_outline, color: AppColors.danger),
              title: Text(
                  supervisor.deletionPending
                      ? headSupervisorText(context, arabic: 'طلب الحذف مرفوع', english: 'Deletion requested')
                      : headSupervisorText(context, arabic: 'طلب حذف المشرف', english: 'Request deletion'),
                  style: TextStyle(color: AppColors.danger)),
              onTap: () { Navigator.pop(context); onDelete(); }),
        ]))),
      );
}

/// اسم نوع مدير الحركة (تجار / تشغيلي / عام). فاضي = مش مدير حركة أو نوعه ما وصلش.
String headManagerKindLabel(BuildContext context, String kind) => switch (kind) {
      'merchants' => headSupervisorText(context,
          arabic: 'مدير حركة التجار', english: 'Merchants traffic manager'),
      'operations' => headSupervisorText(context,
          arabic: 'مدير حركة تشغيلي', english: 'Operations traffic manager'),
      'general' => headSupervisorText(context,
          arabic: 'مدير حركة عام', english: 'General traffic manager'),
      _ => '',
    };

/// شارة نوع مدير الحركة، لكل نوع لونه وأيقونته.
class HeadManagerKindBadge extends StatelessWidget {
  const HeadManagerKindBadge(this.kind, {super.key});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = switch (kind) {
      'merchants' => (Icons.storefront_outlined, AppColors.warningLight, AppColors.warningDark),
      'general' => (Icons.public, AppColors.primaryDark, Colors.white),
      _ => (Icons.hub_outlined, AppColors.infoLight, AppColors.infoDark),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        MotionIcon(icon, size: 13, color: fg),
        const SizedBox(width: 5),
        Flexible(
          child: Text(headManagerKindLabel(context, kind),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool dark;
  const _ActionButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.ink;
    return Material(
      color: dark ? AppColors.primaryDark : AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 42,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) MotionIcon(icon, size: 17, color: fg),
              if (icon != null) const SizedBox(width: 4),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: fg)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
