import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_finance_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/decisions/admin_deletions_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/decisions/admin_server_escalations_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';

/// تاب «القرارات»: صندوق وارد واحد لكل اللي مستني الأدمن.
/// 0 = التصعيدات (من السيرفر، بالحسم والإسناد)، 1 = التنبيهات المالية والنسب، 2 = طلبات الحذف.
/// الترتيب ثابت عشان الرئيسية بتفتح 0 و1 بالرقم.
class AdminDecisionsScreen extends StatelessWidget {
  /// التبويب المختار؛ الرئيسية بتستخدمه تفتح المالية.
  final ValueNotifier<int> tab;

  const AdminDecisionsScreen({super.key, required this.tab});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, selected, _) => ColoredBox(
        color: AppColors.scaffold,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AdminSegmentedTabs(
                labels: [
                  adminText(context, ar: 'التصعيدات', en: 'Escalations'),
                  adminText(context, ar: 'المالية', en: 'Finance'),
                  adminText(context, ar: 'طلبات الحذف', en: 'Deletions'),
                ],
                icons: const [
                  Icons.warning_amber_rounded,
                  Icons.account_balance_wallet_outlined,
                  Icons.delete_sweep_outlined,
                ],
                selected: selected.clamp(0, 2),
                onChanged: (i) => tab.value = i,
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: selected.clamp(0, 2),
                children: const [
                  AdminServerEscalationsScreen(),
                  AdminFinanceScreen(),
                  AdminDeletionsScreen(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
