import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_cash_overview_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_orders_monitor_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_tm_decisions_review_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

/// أول صفحة الطلبات عند المدير التنفيذي: متابعة الطلبات الشغالة، ومراجعة
/// قرارات مديرين الحركة، والكاش مع المناديب، وتنويه إن نزاعات التوصيل بتوصله
/// بعد مشرف المناديب ومدير الحركة.
class BossOversightShortcuts extends StatelessWidget {
  const BossOversightShortcuts({super.key});

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    Widget tile(IconData icon, String title, String hint, Widget page) => Expanded(
          child: OpsCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(10),
            onTap: () => pushPage<void>(context, page),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: AppColors.primaryDark, size: 22),
              const SizedBox(height: 6),
              Text(title,
                  maxLines: 2,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.ink, height: 1.3)),
              const SizedBox(height: 2),
              Text(hint, maxLines: 2, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary, height: 1.3)),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        tile(Icons.radar_outlined, t('متابعة الطلبات', 'Orders monitor'), t('الشغالة والمتعطلة', 'Active & stuck'),
            const HeadOrdersMonitorScreen()),
        const SizedBox(width: 8),
        tile(Icons.gavel_rounded, t('قرارات مديرين الحركة', "Managers' decisions"), t('راجعها وألغي أي قرار', 'Review & reverse'),
            const HeadTmDecisionsReviewScreen()),
        const SizedBox(width: 8),
        tile(Icons.payments_outlined, t('الكاش مع المناديب', 'Couriers cash'), t('والعهد في كل محافظة', 'And custody'),
            const HeadCashOverviewScreen()),
      ]),
      const SizedBox(height: 10),
      OpsNote(
        t('نزاعات التوصيل بتبدأ عند مشرف المناديب (24 ساعة) ثم مدير الحركة (لحد 48 ساعة)، وبتوصلك هنا بعدها أو لو المحافظة مفيهاش حد. ابحث برقم الطلب تلاقي أي نزاع مفتوح.',
            'Delivery disputes start with the couriers supervisor (24h) then the traffic manager (until 48h); they reach you after that or when nobody covers the governorate. Search by order number to find any open dispute.'),
        margin: EdgeInsets.zero,
      ),
    ]);
  }
}
