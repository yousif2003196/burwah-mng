import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/add_courier_screen.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cash_limits_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_messages_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/custody_deposit_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/custody_handover_requests_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/decision_log_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/delivery_disputes_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_requests_screen.dart';

/// Couriers supervisor account (Profile.png): details + who they follow,
/// wallet, custody collected from couriers + deposit, and the menu.
class CouriersSupervisorProfileScreen extends StatefulWidget {
  const CouriersSupervisorProfileScreen({super.key, required this.onLogout, this.onAccountSettings});
  final VoidCallback onLogout;
  final VoidCallback? onAccountSettings;

  @override
  State<CouriersSupervisorProfileScreen> createState() => _CouriersSupervisorProfileScreenState();
}

class _CouriersSupervisorProfileScreenState extends State<CouriersSupervisorProfileScreen> {
  late final _cubit = RemoteCubit<CouriersSupervisorProfile>(csRepo.profile)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsRemoteList<CouriersSupervisorProfile>(
      cubit: _cubit,
      builder: (context, p) {
        final cities = p.isGeneral
            ? ''
            : p.allCities
            ? tr(context, 'كل مدن المحافظة', 'All cities')
            : p.cities.map((c) => isArabic(context) ? c.name : c.nameEn).join('، ');
        return [
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                OpsAvatar(name: p.name, image: p.image, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.ink)),
                    Text(p.isGeneral ? tr(context, 'مشرف المناديب العام', 'General couriers supervisor') : tr(context, 'مشرف المناديب · ${p.governorate}', 'Couriers supervisor · ${p.governorate}'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    Text([p.email, p.phone].where((s) => s.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              OpsNote(
                [
                  if (p.managerName.isNotEmpty) tr(context, 'بيتبع: ${p.managerName} (مدير الحركة)${p.isGeneral ? '' : ' · ${p.governorate}'}', 'Follows: ${p.managerName} (traffic manager)${p.isGeneral ? '' : ' · ${p.governorate}'}'),
                  if (p.isGeneral) tr(context, 'بتستلم مناديب وطلبات كل المناطق اللي مفيهاش مشرف مناديب.', 'You handle couriers and orders of every area without a couriers supervisor.'),
                  if (cities.isNotEmpty) tr(context, 'المدن: $cities', 'Cities: $cities'),
                ].join('\n'),
                margin: EdgeInsets.zero,
              ),
            ]),
          ),
          if (context.can(Permission.withdraw)) const SupervisorWalletCard(),
          OpsCard(
            color: AppColors.warningLight,
            borderColor: AppColors.warningBorder,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, 'عهدة معايا من المناديب', 'Custody collected from couriers'),
                  style: TextStyle(color: AppColors.warningDark, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(money(p.custodyOnHand), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
              if (p.pendingDeposits > 0)
                Text(tr(context, 'إيداعات بتتراجع: ${money(p.pendingDeposits)}', 'Deposits under review: ${money(p.pendingDeposits)}'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              // المناديب بيبعتوا طلب تسليم العهدة من التطبيق، والمشرف بيأكّد اللي استلمه فيتضاف هنا.
              OpsButton(
                label: p.handoverRequests > 0
                    ? tr(context, 'استلام العهدة من المناديب (${p.handoverRequests})', 'Custody from couriers (${p.handoverRequests})')
                    : tr(context, 'استلام العهدة من المناديب', 'Custody from couriers'),
                icon: Icons.move_to_inbox_outlined,
                kind: p.handoverRequests > 0 ? OpsButtonKind.primary : OpsButtonKind.outline,
                onPressed: () async {
                  await pushPage<void>(context, const CustodyHandoverRequestsScreen());
                  _cubit.load();
                },
              ),
              const SizedBox(height: 8),
              OpsButton(
                label: tr(context, 'إيداع في حساب الشركة ورفع الإيصال', 'Deposit to company account'),
                icon: Icons.upload_file_outlined,
                kind: OpsButtonKind.warning,
                onPressed: () async {
                  await pushPage<void>(context, const CustodyDepositScreen());
                  _cubit.load();
                },
              ),
            ]),
          ),
          OpsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              // مشرف المناديب يضيف مندوب من حسابه بكل بياناته ومستنداته.
              OpsMenuTile(icon: Icons.person_add_alt_1_outlined, title: tr(context, 'إضافة مندوب', 'Add courier'),
                  hint: tr(context, 'بكل بياناته ومستنداته، في نطاقك', 'With all his data, in your area'),
                  onTap: () => pushPage<bool>(context, const AddCourierScreen())),
              if (!p.isGeneral)
              OpsMenuTile(icon: Icons.add_location_alt_outlined, title: tr(context, 'توسيع نطاقي', 'Expand my area'),
                  hint: tr(context, 'اطلب مدن زيادة من مدير الحركة', 'Ask for more cities'),
                  onTap: () => pushPage<void>(context, const ScopeExpansionScreen())),
              OpsMenuTile(icon: Icons.fact_check_outlined, title: tr(context, 'مراجعة طلبات المناديب', 'Courier order review'),
                  hint: tr(context, 'صور الاستلام والتسليم وتأكيد الطلب', 'Pickup / delivery photos and confirmation'),
                  onTap: () => pushPage<void>(context, const CourierOrderReviewScreen())),
              OpsMenuTile(icon: Icons.payments_outlined, title: tr(context, 'طلبات الكاش', 'Cash orders'),
                  hint: tr(context, 'الدفع عند الاستلام: اتأكد إنه مش وهمي واقبله أو اسنده أو ارفضه', 'Cash on delivery: approve, assign or reject'),
                  onTap: () => pushPage<void>(context, const CodApprovalsScreen())),
              OpsMenuTile(icon: Icons.hourglass_bottom_rounded, title: tr(context, 'طلبات محدش قبلها', 'Orders nobody accepted'),
                  hint: tr(context, 'عدّى عليها ساعتين ومندوب ماقبلهاش', 'No courier accepted within 2 hours'),
                  onTap: () => pushPage<void>(context, const StaleOrdersScreen())),
              OpsMenuTile(icon: Icons.report_problem_outlined, title: tr(context, 'نزاعات التوصيل', 'Delivery disputes'),
                  hint: tr(context, 'العميل بيقول ما وصلش', 'Not received'),
                  onTap: () => pushPage<void>(context, const DeliveryDisputesScreen())),
              OpsMenuTile(icon: Icons.history, title: tr(context, 'سجل قراراتي', 'My decisions'),
                  onTap: () => pushPage<void>(context, const DecisionLogScreen())),
              OpsMenuTile(icon: Icons.forum_outlined, title: tr(context, 'المحادثات والبث', 'Messages & broadcast'),
                  onTap: () => pushPage<void>(context, const CourierMessagesScreen())),
              // حدود العهدة بيحددها المدير المالي، والمشرف بيشوفها بس.
              OpsMenuTile(icon: Icons.speed_outlined, title: tr(context, 'حدود العهدة', 'Cash limits'),
                  hint: tr(context, 'بيحددها المدير المالي', 'Set by the finance supervisor'),
                  onTap: () => pushPage<void>(context, const CashLimitsScreen())),
              if (widget.onAccountSettings != null)
                OpsMenuTile(icon: Icons.settings_outlined, title: tr(context, 'إعدادات الحساب', 'Account settings'), onTap: widget.onAccountSettings),
              OpsMenuTile(icon: Icons.logout, title: tr(context, 'تسجيل الخروج', 'Log out'), danger: true, onTap: widget.onLogout),
            ]),
          ),
        ];
      },
    );
  }
}
