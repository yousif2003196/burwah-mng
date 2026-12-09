import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_requests_screen.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_audit_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_broadcast_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_couriers_supervisors_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_decisions_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_flow_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_merchants_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/delivery_disputes_screen.dart' show DeliveryDisputesScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applications_screen.dart' show CourierApplicationsScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart' show StaleOrdersScreen;
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_location_requests_screen.dart';

/// More (TM_More.png): the manager's details and who they follow, the wallet
/// (shared withdraw widgets), and the menu.
class TmMoreScreen extends StatefulWidget {
  const TmMoreScreen({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<TmMoreScreen> createState() => _TmMoreScreenState();
}

class _TmMoreScreenState extends State<TmMoreScreen> {
  late final _cubit = RemoteCubit<Json>(tmApi.profile)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsRemoteList<Json>(
      cubit: _cubit,
      builder: (context, p) {
        final name = p.str('name');
        final gov = isArabic(context) || p.str('governorateEn').isEmpty ? p.str('governorate') : p.str('governorateEn');
        return [
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                OpsAvatar(name: name, image: p.strOrNull('image'), size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.ink)),
                    Text(gov.isEmpty ? tr(context, 'مدير الحركة', 'Traffic manager') : tr(context, 'مدير الحركة · مشرفينه في: $gov', 'Traffic manager · supervisors in: $gov'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    Text([p.str('email'), p.str('phone')].where((s) => s.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              OpsNote(tr(context, 'بيتبع: المدير التنفيذي', 'Follows: executive manager'), margin: EdgeInsets.zero),
              const SizedBox(height: 10),
              OpsStatsRow(tiles: [
                OpsStatTile(value: '${p.integer('supervisorsCount')}', label: tr(context, 'مشرف', 'Supervisors')),
                OpsStatTile(value: '${p.integer('citiesCount')}', label: tr(context, 'مدينة', 'Cities')),
                OpsStatTile(value: '${p.integer('actionsToday')}', label: tr(context, 'إجراء النهارده', 'Actions today')),
              ]),
              if (p.integer('undistributedCount') > 0) ...[
                const SizedBox(height: 10),
                OpsNote(
                  tr(context, '${p.integer('undistributedCount')} مشرف لسه متوزّعش على مدن',
                      '${p.integer('undistributedCount')} supervisors are not assigned to cities yet'),
                  tone: OpsTone.warning,
                  margin: EdgeInsets.zero,
                ),
              ],
            ]),
          ),
          const SupervisorWalletCard(),
          OpsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              OpsMenuTile(icon: Icons.hourglass_bottom_rounded, title: tr(context, 'طلبات محدش قبلها', 'Orders nobody accepted'),
                  hint: tr(context, 'اللي صعّدها مشرف المناديب ليك', 'Escalated to you by couriers supervisors'),
                  onTap: () => pushPage<void>(context, const StaleOrdersScreen())),
              OpsMenuTile(icon: Icons.report_problem_outlined, title: tr(context, 'نزاعات التوصيل', 'Delivery disputes'),
                  onTap: () => pushPage<void>(context, const DeliveryDisputesScreen(asManager: true))),
              // مناديب جداد في نطاقه (مناطق مشرفينه) ومفيش مشرف مناديب مغطّي مكانهم: يقرر أو يسندهم لمشرفين المناديب بتوعه.
              OpsMenuTile(icon: Icons.how_to_reg_outlined, title: tr(context, 'طلبات مناديب من غير مشرف', 'Courier requests without a supervisor'),
                  onTap: () => pushPage<void>(context, OpsPage(
                        title: tr(context, 'طلبات مناديب من غير مشرف', 'Courier requests without a supervisor'),
                        subtitle: tr(context, 'في نطاق مشرفينك', "In your supervisors' areas"),
                        body: const CourierApplicationsScreen(asManager: true),
                      ))),
              // إعلانات وطلبات المناطق اللي مفيهاش مشرف عند المدير التنفيذي (هو اللي بيوزّعها)،
              // لأن مدير الحركة مش مربوط بمحافظة.
              OpsMenuTile(icon: Icons.storefront_outlined, title: tr(context, 'تجار بدون إشراف (التوزيع على المشرفين)', 'Unassigned merchants'),
                  onTap: () => pushPage<void>(context, const TmMerchantsScreen())),
              // تجار طالبين يغيّروا مكان/عنوان المحل ومشرفهم موقوف أو ملوش مشرف: مدير الحركة يوافق أو يرفض.
              OpsMenuTile(icon: Icons.edit_location_alt_outlined, title: tr(context, 'طلبات تغيير عنوان المحلات', 'Shop address change requests'),
                  onTap: () => pushPage<void>(context, const MerchantLocationRequestsScreen())),
              OpsMenuTile(icon: Icons.campaign_outlined, title: tr(context, 'إشعارات ورسائل المشرفين', 'Notify supervisors'),
                  onTap: () => pushPage<void>(context, const TmBroadcastScreen())),
              OpsMenuTile(icon: Icons.delivery_dining_outlined, title: tr(context, 'مشرف المناديب', 'Couriers supervisor'),
                  onTap: () => pushPage<void>(context, const TmCouriersSupervisorsScreen())),
              OpsMenuTile(icon: Icons.assessment_outlined, title: tr(context, 'شغل المشرفين (المتعلّق عند كل مشرف وتقاريره)', "Supervisors' work reports"),
                  onTap: () => pushPage<void>(context, const TmPendingWorkScreen())),
              OpsMenuTile(icon: Icons.timeline_outlined, title: tr(context, 'نشاط المشرفين (كل القرارات)', "Supervisors' activity"),
                  onTap: () => pushPage<void>(context, const TmActivityScreen())),
              OpsMenuTile(icon: Icons.fact_check_outlined, title: tr(context, 'المعلّق والمرفوض بانتظارك', 'Held & rejected for you'),
                  onTap: () => pushPage<void>(context, const TmDecisionsScreen())),
              OpsMenuTile(icon: Icons.account_tree_outlined, title: tr(context, 'مجرى سير العمل', 'Workflow'),
                  onTap: () => pushPage<void>(context, const TmFlowScreen())),
              OpsMenuTile(icon: Icons.policy_outlined, title: tr(context, 'السجل الرقابي', 'Audit log'),
                  onTap: () => pushPage<void>(context, const TmAuditScreen())),
              OpsMenuTile(icon: Icons.receipt_long_outlined, title: tr(context, 'طلبات السحب', 'Withdrawal requests'),
                  onTap: () => pushPage<void>(context, const WithdrawRequestsScreen())),
              OpsMenuTile(icon: Icons.logout, title: tr(context, 'تسجيل الخروج', 'Log out'), danger: true, onTap: widget.onLogout),
            ]),
          ),
        ];
      },
    );
  }
}
