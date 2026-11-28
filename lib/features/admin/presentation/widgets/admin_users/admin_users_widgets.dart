import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_managed_account_store.dart';
import 'package:barwah_app/features/admin/domain/entities/head_account.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';

/// Arabic label for an allowed/denied permission, as stored in audit records.
String adminOnOffLabel(bool value) => value ? 'مسموح' : 'ممنوع';

/// The two KPI cards at the top of the accounts screen.
class AdminUsersKpiRow extends StatelessWidget {
  const AdminUsersKpiRow({
    super.key,
    required this.supervisors,
    required this.heads,
    required this.activeHeads,
    required this.decidedToday,
  });

  final List<HeadSupervisorRecord> supervisors;
  final List<HeadAccountRecord> heads;
  final int activeHeads;
  final int decidedToday;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AdminKpiCard(
                icon: Icons.verified_user_outlined,
                tag: adminText(context, ar: 'الكادر الإشرافي النشط', en: 'Active supervisory staff'),
                tagTone: AdminTone.success,
                value: '${supervisors.where((item) => !item.suspended).length}',
                caption: adminText(context, ar: 'مشرفاً نشطا', en: 'active'),
                valueColor: AppColors.ink,
                note: adminText(context,
                    ar: 'من أصل ${supervisors.length} مشرف',
                    en: 'of ${supervisors.length} supervisors'),
                noteColor: AppColors.successDark,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AdminKpiCard(
                icon: Icons.payments_outlined,
                tag: adminText(context, ar: 'رؤساء المشرفين النشطون', en: 'Active heads'),
                tagTone: AdminTone.info,
                value: '$activeHeads',
                caption: adminText(context, ar: 'من ${heads.length} حساب', en: 'of ${heads.length} accounts'),
                note: adminText(context,
                    ar: 'قرارات الأدمن اليوم: $decidedToday',
                    en: "Admin decisions today: $decidedToday"),
                noteColor: AppColors.successDark,
              ),
            ),
          ],
        ),
      );
}

/// Search field plus the sort-by-name toggle.
class AdminUsersSearchRow extends StatelessWidget {
  const AdminUsersSearchRow({
    super.key,
    required this.sortByName,
    required this.onQueryChanged,
    required this.onToggleSort,
  });

  final bool sortByName;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onToggleSort;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: AdminSearchField(
              hint: adminText(context,
                  ar: 'ابحث بالاسم، رقم الهاتف، أو كود المشرف...',
                  en: 'Search by name, phone, or supervisor code...'),
              onChanged: onQueryChanged,
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onToggleSort,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: MotionIcon(Icons.sort_by_alpha_rounded,
                    color: sortByName ? AppColors.info : AppColors.ink),
              ),
            ),
          ),
        ],
      );
}

/// Full-width "add account" button used by both account tabs.
class AdminAddAccountButton extends StatelessWidget {
  const AdminAddAccountButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryDark,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          icon: MotionIcon(icon, color: AppPalette.teal34D399),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
}

class AdminListLoading extends StatelessWidget {
  const AdminListLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(child: CircularProgressIndicator()),
      );
}

class AdminNoResults extends StatelessWidget {
  const AdminNoResults({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Text(adminText(context, ar: 'لا توجد نتائج', en: 'No results'),
              style: TextStyle(color: AppColors.textSecondary)),
        ),
      );
}

/// Info card with the accounts export action.
class AdminExportAccountsCard extends StatelessWidget {
  const AdminExportAccountsCard({super.key, required this.onExport});

  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) => AdminCard(
        color: AppColors.infoLight,
        borderColor: AppColors.infoBorder,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: MotionIcon(Icons.shield_outlined, color: AppColors.info),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adminText(context,
                        ar: 'سجل مراجعة الصلاحيات النشطة',
                        en: 'Active permissions review log'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink),
                  ),
                  Text(
                    adminText(context,
                        ar: 'تصدير قائمة رؤساء المشرفين والمشرفين التنفيذيين',
                        en: 'Export heads and executive supervisors'),
                    style: TextStyle(
                        fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onExport,
              icon: const MotionIcon(Icons.download_rounded, size: 15),
              label: Text(adminText(context, ar: 'تصدير تقرير', en: 'Export')),
            ),
          ],
        ),
      );
}

/// One executive supervisor in the accounts list.
class AdminSupervisorRow extends StatelessWidget {
  const AdminSupervisorRow({super.key, required this.item, required this.onTap});

  final HeadSupervisorRecord item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = item.deletionPending
        ? AdminTone.warning
        : item.suspended
            ? AdminTone.danger
            : AdminTone.success;
    final label = item.deletionPending
        ? adminText(context, ar: 'حذف معلّق', en: 'Deletion pending')
        : item.suspended
            ? adminText(context, ar: 'موقوف', en: 'Suspended')
            : adminText(context, ar: 'نشط', en: 'Active');
    return AdminListRow(
      icon: Icons.person_outline,
      color: adminToneColor(tone),
      title: item.name,
      subtitle: '${item.department} • ${item.id}',
      trailing: AdminChip(label: label, tone: tone),
      onTap: onTap,
    );
  }
}

/// Bottom sheet with an executive supervisor's details and actions.
class AdminSupervisorSheet extends StatelessWidget {
  const AdminSupervisorSheet({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onToggleSuspension,
  });

  final HeadSupervisorRecord item;
  final VoidCallback onEdit;
  final VoidCallback onToggleSuspension;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            MotionIcon(icon, size: 16, color: AppColors.info),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.name,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink)),
          const SizedBox(height: 4),
          Text('${item.department} • ${item.id}',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          if (item.email.isNotEmpty) line(Icons.alternate_email, item.email),
          if (item.phone.isNotEmpty) line(Icons.phone_outlined, item.phone),
          line(Icons.place_outlined, '${item.city} • ${item.area}'),
          line(
              Icons.fact_check_outlined,
              adminText(context,
                  ar: 'مراجعة الإعلانات: ${adminOnOffLabel(item.reviewAds)} • الإخفاء: ${adminOnOffLabel(item.hideAds)}',
                  en: 'Review ads: ${item.reviewAds ? 'on' : 'off'} • Hide ads: ${item.hideAds ? 'on' : 'off'}')),
          if (item.deletionPending)
            line(Icons.delete_outline,
                adminText(context,
                    ar: 'طلب حذف معلّق: ${item.deletionReason}',
                    en: 'Pending deletion request: ${item.deletionReason}')),
          if (item.suspended && item.suspensionReason.isNotEmpty)
            line(Icons.pause_circle_outline, item.suspensionReason),
          const SizedBox(height: 10),
          if (!AdminManagedAccountStore().manages(item.id) &&
              !item.deletionPending) ...[
            SizedBox(
              width: double.infinity,
              height: 46,
              child: AdminPrimaryButton(
                label: adminText(context,
                    ar: 'تعديل القسم والنطاق', en: 'Edit department & area'),
                color: AppColors.primaryDark,
                outlined: true,
                onPressed: () {
                  Navigator.pop(context);
                  onEdit();
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            height: 46,
            child: AdminPrimaryButton(
              label: item.suspended
                  ? adminText(context, ar: 'إعادة تفعيل المشرف', en: 'Reactivate supervisor')
                  : adminText(context, ar: 'إيقاف المشرف', en: 'Suspend supervisor'),
              color: item.suspended ? AppColors.successDark : AppColors.dangerDark,
              onPressed: () {
                Navigator.pop(context);
                onToggleSuspension();
              },
            ),
          ),
        ],
      ),
    );
  }
}
