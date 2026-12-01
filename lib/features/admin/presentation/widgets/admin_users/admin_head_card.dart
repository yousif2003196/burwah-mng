import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/domain/entities/head_account.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class AdminHeadCard extends StatelessWidget {
  final HeadAccountRecord head;
  final int supervisorsCount;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const AdminHeadCard({super.key, 
    required this.head,
    required this.supervisorsCount,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final tone = head.suspended ? AdminTone.danger : AdminTone.success;
    final avatarText =
        head.id.length >= 3 ? head.id.substring(head.id.length - 3) : head.id;
    final permissions = head.permissions
        .map((item) => adminText(context, ar: item.labelAr, en: item.labelEn))
        .join(' • ');
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.surfaceLight,
                child: Text(
                  avatarText,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: AppColors.ink),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      head.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${adminText(context, ar: 'رئيس مشرفين', en: 'Head of supervisors')} • ${head.sector}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: head.suspended
                            ? AppColors.textSecondary
                            : AppColors.successDark,
                      ),
                    ),
                  ],
                ),
              ),
              AdminChip(
                label: head.suspended
                    ? adminText(context, ar: 'موقوف', en: 'Suspended')
                    : adminText(context, ar: 'نشط', en: 'Active'),
                tone: tone,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MotionIcon(Icons.tag, size: 14, color: AppColors.textSecondary),
                    Flexible(
                      child: Text(head.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const Spacer(),
                    if (head.phone.isNotEmpty) ...[
                      Flexible(
                        child: Text(head.phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 4),
                      MotionIcon(Icons.phone, size: 14, color: AppColors.info),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    MotionIcon(Icons.alternate_email, size: 15, color: AppColors.info),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(head.email,
                          textDirection: TextDirection.ltr,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    MotionIcon(Icons.groups_2_outlined, size: 15, color: AppColors.info),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        adminText(context,
                            ar: 'المشرفون في النظام: $supervisorsCount',
                            en: 'Supervisors in the system: $supervisorsCount'),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AdminInfoBox(
            icon: head.suspended
                ? Icons.warning_amber_rounded
                : Icons.verified_outlined,
            title: head.suspended
                ? adminText(context, ar: 'سبب الإيقاف:', en: 'Suspension reason:')
                : adminText(context,
                    ar: 'القطاع: ${head.sector}\nالصلاحيات:',
                    en: 'Sector: ${head.sector}\nPermissions:'),
            body: head.suspended
                ? head.suspensionReason
                : (permissions.isEmpty
                    ? adminText(context,
                        ar: 'لا توجد صلاحيات ممنوحة بعد.', en: 'No permissions granted yet.')
                    : permissions),
            tone: head.suspended ? AdminTone.danger : AdminTone.info,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: AdminPrimaryButton(
                  label: head.suspended
                      ? adminText(context, ar: 'إعادة التفعيل', en: 'Reactivate')
                      : adminText(context, ar: 'تعديل الصلاحيات', en: 'Edit permissions'),
                  color: head.suspended ? AppColors.dangerDark : AppColors.primaryDark,
                  onPressed: head.suspended ? onToggle : onEdit,
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<int>(
                tooltip: adminText(context, ar: 'المزيد', en: 'More'),
                onSelected: (value) {
                  switch (value) {
                    case 0:
                      onToggle();
                    case 1:
                      onEdit();
                    default:
                      onDelete();
                  }
                },
                itemBuilder: (_) => [
                  if (!head.suspended)
                    PopupMenuItem(
                      value: 0,
                      child: Text(adminText(context, ar: 'إيقاف الحساب', en: 'Suspend account')),
                    ),
                  if (head.suspended)
                    PopupMenuItem(
                      value: 1,
                      child: Text(adminText(context, ar: 'تعديل البيانات', en: 'Edit details')),
                    ),
                  PopupMenuItem(
                    value: 2,
                    child: Text(
                      adminText(context, ar: 'حذف الحساب', en: 'Delete account'),
                      style: TextStyle(color: AppColors.dangerDark),
                    ),
                  ),
                ],
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: const MotionIcon(Icons.more_vert, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
