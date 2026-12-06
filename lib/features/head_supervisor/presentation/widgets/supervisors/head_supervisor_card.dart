import 'package:flutter/material.dart';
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
      'قسم المنتجات الجديدة' => headSupervisorText(context,
          arabic: supervisor.department, english: 'New products'),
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
                    Text('${supervisor.id} • $department',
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
                Expanded(
                  child: Text(
                      supervisor.area.isEmpty && supervisor.city.isEmpty
                          ? headSupervisorText(context,
                              arabic: 'النطاق مش متحدد', english: 'No scope set')
                          : [supervisor.area, supervisor.city]
                              .where((part) => part.isNotEmpty)
                              .toSet()
                              .join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600)),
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

class _ActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final Color? textColor;
  final bool dark;
  final bool iconOnly;
  final String? tooltip;
  const _ActionButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.textColor,
    this.dark = false,
    this.iconOnly = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : textColor ?? AppColors.ink;
    final button = Material(
      color: dark ? AppColors.primaryDark : color ?? AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 42,
          width: iconOnly ? 46 : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) MotionIcon(icon, size: 17, color: fg),
              if (icon != null && !iconOnly) const SizedBox(width: 4),
              if (!iconOnly)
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
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
