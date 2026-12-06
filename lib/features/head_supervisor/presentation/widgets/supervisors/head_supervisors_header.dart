import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class HeadSupervisorsHeading extends StatelessWidget {
  final int count;
  final VoidCallback onAdd;

  const HeadSupervisorsHeading({super.key, required this.count, required this.onAdd});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(
                        headSupervisorText(context,
                            arabic: 'إدارة المشرفين',
                            english: 'Supervisor management'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ),
                  const SizedBox(width: 8),
                  HeadSupervisorsCountPill(
                      label: headSupervisorText(context,
                          arabic: '$count مشرفاً', english: '$count')),
                ]),
                const SizedBox(height: 4),
                Text(
                    headSupervisorText(context,
                        arabic:
                            'متابعة كادر الإشراف الميداني وتفويض الصلاحيات للأقسام الأربعة',
                        english:
                            'Manage field supervisors and delegate access across departments'),
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      );
}

class HeadSupervisorsCountPill extends StatelessWidget {
  final String label;
  const HeadSupervisorsCountPill({super.key, required this.label});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: AppColors.infoLight,
            borderRadius: BorderRadius.circular(12)),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.infoDark)),
      );
}

class HeadSupervisorsFilterBar extends StatelessWidget {
  final String selected;
  final List<HeadSupervisorsFilter> filters;
  final ValueChanged<String> onChanged;
  const HeadSupervisorsFilterBar({super.key, 
    required this.selected,
    required this.filters,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final filter in filters)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  selected: selected == filter.key,
                  onSelected: (_) => onChanged(filter.key),
                  avatar: MotionIcon(
                    filter.icon,
                    size: 16,
                    color: selected == filter.key
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                  label: CountText('${filter.label} ${filter.count}',
                      style: const TextStyle(fontSize: 12)),
                  selectedColor: AppColors.primaryDark,
                  backgroundColor: AppColors.surface,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected == filter.key
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                  side: BorderSide(
                      color: selected == filter.key
                          ? Colors.transparent
                          : AppColors.cardBorder),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                ),
              ),
          ],
        ),
      );
}

class HeadSupervisorsFilter {
  final String key;
  final String label;
  final int count;
  final IconData icon;

  const HeadSupervisorsFilter(this.key, this.label, this.count, this.icon);
}

class HeadSupervisorsGovernanceNote extends StatelessWidget {
  const HeadSupervisorsGovernanceNote({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primaryDark,
              child: MotionIcon(Icons.verified_user_outlined,
                  size: 18, color: Colors.white)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    headSupervisorText(context,
                        arabic: 'صلاحيات المدير التنفيذي',
                        english: 'Head supervisor powers'),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 5),
                Text(
                    headSupervisorText(context,
                        arabic:
                            'الإضافة والتعليق والصلاحيات وإنهاء الجلسات تتنفذ فورًا وتتسجل في سجل المشرف. حذف المشرف نهائيًا بيتبعت للأدمن ومش بيتنفذ إلا بعد موافقته.',
                        english:
                            'Adding, suspending, permissions and ending sessions apply immediately and are logged on the supervisor\'s record. Permanent deletion goes to the admin and only happens after approval.'),
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.textSecondary)),
              ],
            ),
          ),
        ]),
      );
}
