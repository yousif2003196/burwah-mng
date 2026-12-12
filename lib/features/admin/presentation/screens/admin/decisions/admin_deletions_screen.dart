import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_request_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';

/// طلبات الحذف اللي محتاجة قرار الأدمن:
/// - حذف المشرفين (اللي المدير التنفيذي أو مدير الحركة رفعه) وحذف فروع سوق بروة: من السيرفر
///   عن طريق [AdminRequestsBuilder] (بيدمج `BossOfSupervisor/deletion-requests` وطلبات الفروع، والقرار بيتنفذ هناك).
/// - طلبات حذف إعلانات VIP (`api/AdDeletionRequests`): شاشة مشرف المنتجات نفسها.
class AdminDeletionsScreen extends StatefulWidget {
  const AdminDeletionsScreen({super.key});

  @override
  State<AdminDeletionsScreen> createState() => _AdminDeletionsScreenState();
}

class _AdminDeletionsScreenState extends State<AdminDeletionsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return AdminRequestsBuilder(
      builder: (context, all) {
        final deletions = all.where((r) => r.kind == AdminRequestKind.deletion).toList();
        final pending = deletions.where((r) => r.isPending).toList();
        final decided = deletions.where((r) => !r.isPending).toList();
        final shown = _tab == 0 ? pending : decided;
        return AdminPage(children: [
          AdminListRow(
            icon: Icons.workspace_premium_outlined,
            color: AppColors.warning,
            title: adminText(context, ar: 'طلبات حذف إعلانات VIP', en: 'VIP ad deletion requests'),
            subtitle: adminText(context,
                ar: 'صاحب الإعلان طلب حذفه: وافق (مع استرداد الباقي) أو ارفض',
                en: 'The owner asked to delete it: approve (with refund) or reject'),
            onTap: () => pushAdminSubPage(
              context,
              (ar: 'طلبات حذف إعلانات VIP', en: 'VIP ad deletion requests'),
              const PromotionsTab(initialDeletions: true),
            ),
          ),
          const SizedBox(height: 12),
          AdminFilterBar(
            labels: [
              '${adminText(context, ar: 'مستنية قرارك', en: 'Pending')} (${pending.length})',
              '${adminText(context, ar: 'اتقرر فيها', en: 'Decided')} (${decided.length})',
            ],
            selected: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          AdminSectionTitle(
            icon: Icons.person_remove_outlined,
            title: adminText(context, ar: 'حذف المشرفين والفروع', en: 'Supervisor & branch deletions'),
            trailing: '${shown.length}',
          ),
          if (shown.isEmpty)
            AdminEmptyLine(
              text: _tab == 0
                  ? adminText(context, ar: 'مفيش طلبات حذف مستنية قرارك', en: 'No deletion requests waiting')
                  : adminText(context, ar: 'مفيش قرارات سابقة', en: 'No past decisions'),
            )
          else
            AdminRequestList(requests: shown),
        ]);
      },
    );
  }
}
