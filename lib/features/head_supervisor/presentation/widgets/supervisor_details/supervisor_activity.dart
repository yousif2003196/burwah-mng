import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_account_cards.dart';

class SupervisorActivity {
  final String id;
  final String category;
  final String title;
  final String description;
  final String status;
  final String time;
  final IconData icon;
  final String kind;

  /// The ad id when the row is a decision on an ad.
  final int? adId;
  const SupervisorActivity({required this.id, required this.category, required this.title, required this.description, required this.status, required this.time, required this.icon, required this.kind, this.adId});
}

class SupervisorActivityFilters extends StatelessWidget {
  final String selected;
  final List<SupervisorActivity> activities;
  final ValueChanged<String> onChanged;
  const SupervisorActivityFilters({super.key, required this.selected, required this.activities, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final filters = <(String, String, String, int)>[
      ('all', 'الكل', 'All', activities.length),
      ('supervisor_decision', 'قرارات المشرف', 'Supervisor decisions', activities.where((item) => item.kind == 'supervisor_decision').length),
      ('head_action', 'إجراءاتي', 'My actions', activities.where((item) => item.kind == 'head_action').length),
      ('broadcast', 'التوجيهات', 'Directions', activities.where((item) => item.kind == 'broadcast').length),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final filter in filters)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(
              label: CountText('${headSupervisorText(context, arabic: filter.$2, english: filter.$3)} ${filter.$4}', style: const TextStyle(fontSize: 12)),
              selected: selected == filter.$1,
              onSelected: (_) => onChanged(filter.$1),
              showCheckmark: false,
              selectedColor: AppColors.primaryDark,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(color: selected == filter.$1 ? Colors.white : AppColors.textSecondary),
              side: BorderSide(color: selected == filter.$1 ? AppColors.primaryDark : AppColors.cardBorder),
              visualDensity: VisualDensity.compact,
            ),
          ),
      ]),
    );
  }
}

class SupervisorActivityCard extends StatelessWidget {
  final SupervisorActivity activity;
  final VoidCallback onDetails;
  final VoidCallback? onOpenAd;
  const SupervisorActivityCard({super.key, required this.activity, required this.onDetails, this.onOpenAd});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onDetails,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.cardBorder)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              SupervisorDetailsChip(text: activity.id, color: AppColors.infoDark),
              const SizedBox(width: 6),
              Expanded(
                child: Text(activity.category == activity.id ? '' : supervisorActivityText(context, activity.category), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ),
              Text(supervisorActivityText(context, activity.time), style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(10)), child: MotionIcon(activity.icon, size: 19, color: AppColors.infoDark)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(activity.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
                  if (activity.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(supervisorActivityText(context, activity.description), maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary)),
                  ],
                ]),
              ),
            ]),
            if (onOpenAd != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: onOpenAd,
                  icon: const MotionIcon(Icons.open_in_new, size: 15),
                  label: Text(headSupervisorText(context, arabic: 'فتح الإعلان', english: 'Open ad'), style: const TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

String supervisorActivityText(BuildContext context, String text) => headSupervisorText(
      context,
      arabic: text,
      english: switch (text) {
        'توثيق تجاري' => 'Commercial verification',
        'ترويج وإعلان' => 'Promotion and advertising',
        'تحديث ضريبي' => 'Tax update',
        'مراجعة محتوى' => 'Content review',
        'منجز ومعتمد' || 'منجز ومطابق' => 'Completed and approved',
        'بانتظار الموافقة الرقابية' => 'Awaiting oversight approval',
        'نشط ميدانياً' => 'Active in field',
        'معلق لاستيفاء المستندات' => 'Pending documents',
        'مراجعة رخصة الترويج وتعديل هيكل عمولة التوصيل لصالح المتاجر بالتجزئة.' => 'Review the promotion license and adjust delivery commissions for retail stores.',
        'طلب اعتماد وثيقة ضريبية جديدة • مهلة استيفاء المستندات سارٍ (24 ساعة).' => 'Request to approve a new tax document • 24-hour document submission deadline.',
        'تدقيق ومطابقة اشتراطات الإعلان والحملة الترويجية وتأكّد سلامة الأسعار المعلنة.' => 'Verify advertising and campaign requirements and confirm the listed prices are accurate.',
        'توثيق سجل تجاري معتمد وإطلاق باقة حملة التخفيضات الكبرى.' => 'Verify the commercial registration and launch the major sale campaign package.',
        'آخر تحديث اليوم: 11:30 ص' => 'Updated today at 11:30 AM',
        'وارد منذ 45 دقيقة (أولوية مرتفعة)' => 'Received 45 minutes ago (high priority)',
        'تم إشعار المتجر آلياً' => 'Store notified automatically',
        'آخر تحديث: 04:15 م' => 'Updated at 4:15 PM',
        'تم تحديث مؤشرات الأداء.' => 'Performance metrics refreshed.',
        'يتم عرض أحدث سجل أولاً.' => 'Showing the latest record first.',
        'سيتم تجهيز تقرير PDF للسجل الكامل.' => 'The full record PDF will be prepared.',
        _ => text,
      },
    );
