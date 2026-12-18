import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_account_cards.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_activity.dart';

class SupervisorDetailsProfileCard extends StatelessWidget {
  final String name;
  final String id;
  final String department;
  final String status;
  final String avatar;
  final Color color;
  final String email;
  final String phone;
  final String area;
  final String city;

  /// النطاق كله (كل المحافظات)؛ فاضي = المحافظة والمدينة الأساسية.
  final String scopeText;
  const SupervisorDetailsProfileCard({super.key, required this.name, required this.id, required this.department, required this.status, required this.avatar, required this.color, required this.email, required this.phone, required this.area, required this.city, this.scopeText = ''});

  @override
  Widget build(BuildContext context) {
    final active = status == 'نشط ميدانياً' || status == 'نشط';
    final statusText = active ? headSupervisorText(context, arabic: 'نشط', english: 'Active') : supervisorActivityText(context, status);
    final scope = scopeText.isNotEmpty ? scopeText : [area, city].where((p) => p.trim().isNotEmpty).join(' • ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: color,
            child: Text(avatar, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.bold, color: AppColors.ink)),
              const SizedBox(height: 2),
              Text(department, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                SupervisorDetailsChip(text: statusText, color: active ? AppColors.successDark : AppColors.warningDark),
                SupervisorDetailsCountBadge(label: id),
              ]),
            ]),
          ),
        ]),
        if (email.isNotEmpty || phone.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            if (email.isNotEmpty)
              Expanded(child: SupervisorDetailsInfoTile(icon: Icons.mail_outline, label: headSupervisorText(context, arabic: 'البريد', english: 'Email'), value: email)),
            if (email.isNotEmpty && phone.isNotEmpty) const SizedBox(width: 8),
            if (phone.isNotEmpty)
              Expanded(child: SupervisorDetailsInfoTile(icon: Icons.phone_outlined, label: headSupervisorText(context, arabic: 'الهاتف', english: 'Phone'), value: phone)),
          ]),
        ],
        if (scope.isNotEmpty) ...[
          const SizedBox(height: 8),
          SupervisorDetailsInfoTile(icon: Icons.location_on_outlined, label: headSupervisorText(context, arabic: 'نطاق الإشراف', english: 'Supervision scope'), value: scope, wrap: true),
        ],
      ]),
    );
  }
}

/// A small tile: icon + title + value (email/phone/scope).
class SupervisorDetailsInfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// النص الطويل (زي النطاق) ينزل على سطور بدل ما يتقص.
  final bool wrap;
  const SupervisorDetailsInfoTile({super.key, required this.icon, required this.label, required this.value, this.wrap = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            MotionIcon(icon, size: 13, color: AppColors.infoDark),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: 3),
          Text(value, maxLines: wrap ? null : 1, overflow: wrap ? null : TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
        ]),
      );
}

class SupervisorDetailsCountBadge extends StatelessWidget {
  final String label;
  const SupervisorDetailsCountBadge({super.key, required this.label});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.ink)),
      );
}

class SupervisorDetailsMainMetricCard extends StatelessWidget {
  final int count;
  const SupervisorDetailsMainMetricCard({super.key, required this.count});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(15)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [const Spacer(), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [CountText('$count', style: TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.bold, color: AppColors.ink)), const SizedBox(height: 4), Text(headSupervisorText(context, arabic: 'إجمالي الإجراءات المسجلة', english: 'Total recorded actions'), style: TextStyle(fontSize: 10, color: AppColors.textSecondary))]), const SizedBox(width: 10), CircleAvatar(radius: 21, backgroundColor: AppColors.surfaceHighlight, child: MotionIcon(Icons.history, color: AppColors.ink, size: 21))]),
      ]));
}

class SupervisorDetailsSmallMetricCard extends StatelessWidget {
  final String value;
  final String label;
  final String helper;
  final IconData icon;
  const SupervisorDetailsSmallMetricCard({super.key, required this.value, required this.label, required this.helper, required this.icon});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [CircleAvatar(radius: 17, backgroundColor: AppColors.surfaceHighlight, child: MotionIcon(icon, size: 16, color: AppColors.ink)), const Spacer(), CountText(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.ink))]),
        const SizedBox(height: 8),
        Text(label, textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text(helper, textAlign: TextAlign.right, style: TextStyle(fontSize: 8, height: 1.4, color: AppColors.textSecondary)),
      ]));
}
