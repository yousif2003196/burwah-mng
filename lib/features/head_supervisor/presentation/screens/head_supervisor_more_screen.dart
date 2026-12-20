import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart' show OpsPage;
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_cash_blocked_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applications_screen.dart' show CourierApplicationsScreen;
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_market_branches_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_merchants_without_manager_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_name_change_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_location_requests_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_store_name_requests_screen.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_requests_inbox_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_radius_settings_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/used_orders_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_vip_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_settlements_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart' show StaleOrdersScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart' show CodApprovalsScreen;
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_broadcast_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/profile/profile_cards.dart';
import 'package:barwah_app/features/unassigned_reviews/presentation/screens/unassigned_reviews_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_add_requests_screen.dart';

/// The executive manager' "more" tab: platform management tools and general
/// notifications (moved here from the profile).
class HeadSupervisorMoreScreen extends StatefulWidget {
  const HeadSupervisorMoreScreen({super.key});

  @override
  State<HeadSupervisorMoreScreen> createState() => _HeadSupervisorMoreScreenState();
}

class _HeadSupervisorMoreScreenState extends State<HeadSupervisorMoreScreen> {
  /// The current ranges from the server (shown under the ranges settings card).
  String? _ranges;

  /// What is waiting on the three "without a supervisor" queues (null = unknown).
  /// They only fill when a section has no general supervisor (and, for couriers
  /// and items, no general traffic manager), so the count says if there is work.
  int? _couriersWaiting;
  int? _itemsWaiting;
  int? _merchantsWaiting;

  @override
  void initState() {
    super.initState();
    _loadRanges();
    _loadWaiting();
  }

  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  static Object? _data(Object? body) => body is Map ? body['data'] : null;

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  /// Each count loads on its own; one failing leaves just that card without a number.
  Future<void> _loadWaiting() async {
    await Future.wait([
      _count(ApiEndpoints.bossCourierPending, null, (d) => d is List ? d.length : null,
          (n) => _couriersWaiting = n),
      _count('api/UnassignedReviews', {'status': 'open', 'countsOnly': true},
          (d) => d is Map && d['counts'] is Map ? _int((d['counts'] as Map)['open']) : null, (n) => _itemsWaiting = n),
      _count('api/BossOfSupervisor/traffic-managers/merchants-without-manager', {'countOnly': true},
          (d) => d is Map ? _int(d['total']) : null, (n) => _merchantsWaiting = n),
    ]);
  }

  Future<void> _count(String path, Map<String, dynamic>? query, int? Function(Object?) read,
      void Function(int?) apply) async {
    try {
      final response = await _api.get<Object>(path, queryParameters: query);
      final n = read(_data(response.data));
      if (mounted) setState(() => apply(n));
    } on Object catch (e) {
      debugPrint('More tab count for $path failed: $e');
    }
  }

  static String _km(Object? v) {
    if (v is! num) return '—';
    return v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  Future<void> _loadRanges() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(ApiEndpoints.bossRadiusSettings);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map || !mounted) return;
      setState(() {
        _ranges = profileText(
          context,
          'التجار ${_km(data['storeServiceRadiusKm'])} كم • الكباتن ${_km(data['courierMaxTripKm'])} كم • الدراجة ${_km(data['bicycleMaxTripKm'])} كم',
          'Stores ${_km(data['storeServiceRadiusKm'])} km • Captains ${_km(data['courierMaxTripKm'])} km • Bicycle ${_km(data['bicycleMaxTripKm'])} km',
        );
      });
    } on Object {
      // The card keeps its general description if the server isn't available.
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    _loadRanges();
    _loadWaiting();
  }

  Future<void> _showSupervisorBroadcast() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HeadSupervisorBroadcastSheet(),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(profileText(context, 'تم إرسال التعميم للمشرفين.', 'Notice sent to supervisors.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BrandRefreshIndicator(
      onRefresh: _loadRanges,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          ScrollFx(
            child: ProfileSectionHeading(title: profileText(context, 'إدارة المنصة', 'Platform')),
          ),
          const SizedBox(height: 8),
          // مديرين الحركة مبقوش بينشئوا حسابات: بيبعتوا طلب إضافة مشرف وإنت اللي بتنشئه.
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.person_add_alt,
              tint: AppColors.primaryDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات إضافة مشرف', 'Supervisor add requests'),
              subtitle: profileText(context, 'مديرين الحركة طالبين مشرفين جداد: أنشئ الحساب وحدد نطاقه أو ارفض',
                  'Traffic managers asking for new supervisors: create the account and set its area, or reject'),
              onTap: () => _open(const HeadAddRequestsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.workspace_premium_outlined,
              tint: AppColors.warningDark,
              background: AppColors.warningLight,
              title: profileText(context, 'إعلانات VIP والبنرات', 'VIP ads & banners'),
              subtitle: profileText(context, 'حدد عدد إعلانات VIP في البنر وأدر بنرات القسم',
                  'Set the VIP banner limit and manage banners'),
              onTap: () => _open(const HeadSupervisorVipScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.storefront_outlined,
              tint: AppColors.successDark,
              background: AppColors.successLight,
              title: profileText(context, 'فروع سوق برواح', 'Barwah market branches'),
              subtitle: profileText(context, 'أضف الفروع وحساباتها وعدّلها أو اطلب حذفها',
                  'Add, edit and remove market branches'),
              onTap: () => _open(const HeadSupervisorMarketBranchesScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.radar_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'النطاقات', 'Ranges'),
              subtitle: _ranges ??
                  profileText(context, 'نطاقات التجار والكباتن (سعر التوصيل عند المشرف المالي)',
                      'Store and captain ranges (delivery price is set by finance)'),
              onTap: () => _open(const HeadSupervisorRadiusSettingsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.fact_check_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'مراجعة طلبات المناديب', 'Courier order review'),
              subtitle: profileText(context, 'اللي صعّدها مدير الحركة ليك، واللي مفيش حد غيرك مسئول عنها',
                  'Escalated to you by traffic managers, or with nobody else in charge'),
              onTap: () => _open(const CourierOrderReviewScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.handshake_outlined,
              tint: AppColors.primaryDark,
              background: AppColors.infoLight,
              title: profileText(context, 'مراجعة البيع بين المستخدمين', 'User deals review'),
              subtitle: profileText(context, 'صور البائع والمشتري، وتأكيد البيعة قبل إيداع مستحقات البائع',
                  'Seller and buyer photos, confirmed before the seller is paid'),
              onTap: () => _open(const DealReviewScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.recycling_outlined,
              tint: AppColors.primaryDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات المستعمل', 'Used-goods orders'),
              subtitle: profileText(context, 'طلبات المستعمل في المناطق اللي ملهاش مشرف، قبل ما توصل للبائع',
                  'Used-goods orders with no supervisor in charge, before the seller gets them'),
              onTap: () => _open(const UsedOrdersScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.payments_outlined,
              tint: AppColors.warning,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات الكاش', 'Cash orders'),
              subtitle: profileText(context, 'طلبات الدفع عند الاستلام اللي اتصعّدت ليك، واللي مفيش حد غيرك مسئول عنها',
                  'Cash-on-delivery orders escalated to you, or with nobody else in charge'),
              onTap: () => _open(const CodApprovalsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.hourglass_bottom_rounded,
              tint: AppColors.warning,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات محدش قبلها', 'Orders nobody accepted'),
              subtitle: profileText(context, 'طلبات عدّى عليها ساعتين من غير مندوب: اللي اتصعّدت ليك واللي مفيش مشرف مناديب يغطيها',
                  'Orders with no courier after 2 hours: escalated to you or with no couriers supervisor'),
              onTap: () => _open(const StaleOrdersScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.account_balance_wallet_outlined,
              tint: AppColors.successDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات التسوية', 'Settlement requests'),
              subtitle: profileText(context, 'ابعت للمشرف المالي مين يستلم كام وليه، وتابع موافقة الأدمن',
                  'Ask finance to pay someone, and follow the admin approval'),
              onTap: () => _open(const HeadSettlementsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.lock_person_outlined,
              tint: AppColors.danger,
              background: AppColors.infoLight,
              title: profileText(context, 'حسابات الكاش المقفول', 'Cash-locked accounts'),
              subtitle: profileText(context, 'عملاء اتقفل عليهم الدفع عند الاستلام بسبب طلب ماتستلمش، وفك القفل',
                  'Customers locked out of cash after a not-received order; unlock them'),
              onTap: () => _open(const AdminCashBlockedScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.how_to_reg_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات مناديب من غير مشرف', 'Courier requests without a supervisor'),
              count: _couriersWaiting,
              subtitle: profileText(context, 'مناديب جداد مكانهم مفيهوش مشرف مناديب (أو ملهمش مكان): إنت اللي بتقرر أو بتوزّع',
                  'New couriers whose place has no couriers supervisor (or no place): you decide or distribute'),
              // الشاشة معمولة كتاب جوه شاشة مشرف المناديب (من غير Scaffold)، فكانت
              // بتفتح من غير صفحة ولا رجوع وتطلع خطأ. هنا لازم صفحة كاملة بعنوان ورجوع.
              onTap: () => _open(OpsPage(
                title: profileText(context, 'طلبات مناديب من غير مشرف', 'Courier requests without a supervisor'),
                body: const CourierApplicationsScreen(asManager: true),
              )),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.assignment_late_outlined,
              tint: AppColors.warningDark,
              background: AppColors.warningLight,
              title: profileText(context, 'عناصر بدون مشرف', 'Items without a supervisor'),
              count: _itemsWaiting,
              subtitle: profileText(context, 'إعلانات وطلبات وطلبات انضمام مقدمي خدمة ووصلني في مناطق مفيهاش مشرف من قسمها: اسندها لمشرف أو راجعها',
                  'Ads, requests and provider/Wasalny join applications in areas with no supervisor of their section: assign or review them'),
              onTap: () => _open(const UnassignedReviewsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          // رحلات المطار بقت عند مشرف وصلني (عرض وإلغاء بس).
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.hub_outlined,
              tint: AppColors.warningDark,
              background: AppColors.warningLight,
              title: profileText(context, 'تجار من غير مشرف', 'Merchants without a supervisor'),
              count: _merchantsWaiting,
              subtitle: profileText(context, 'تجار ملهمش مشرف تجار ولا مشرف تجار عام ولا مدير حركة: سلّمهم لمدير حركة يوزّعهم على مشرفينه',
                  'Merchants with no merchants supervisor, general one or traffic manager: hand them to a traffic manager to assign'),
              onTap: () => _open(const HeadMerchantsWithoutManagerScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.badge_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات تغيير الاسم', 'Name-change requests'),
              subtitle: profileText(context, 'وافق على الاسم الجديد أو عدّله قبل الموافقة أو ارفضه بسبب',
                  'Approve, correct then approve, or reject with a reason'),
              onTap: () => _open(const HeadSupervisorNameChangeScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.edit_location_alt_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات تغيير عنوان المحلات', 'Shop address change requests'),
              subtitle: profileText(context, 'كل طلبات التجار لتغيير مكان المحل: تقدر توافق أو ترفض أي طلب، خصوصًا اللي ملهاش مشرف',
                  'Every merchant request to move the shop: approve or reject any, especially those with no supervisor'),
              onTap: () => _open(const MerchantLocationRequestsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.drive_file_rename_outline_rounded,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات تغيير اسم المتاجر', 'Store name change requests'),
              subtitle: profileText(context, 'كل طلبات التجار لتغيير اسم المتجر: تقدر توافق أو ترفض أي طلب، خصوصًا اللي ملهاش مشرف',
                  'Every merchant request to rename the store: approve or reject any, especially those with no supervisor'),
              onTap: () => _open(const MerchantStoreNameRequestsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.add_location_alt_outlined,
              tint: AppColors.infoDark,
              background: AppColors.infoLight,
              title: profileText(context, 'طلبات توسيع النطاق', 'Area expansion requests'),
              subtitle: profileText(context, 'مشرفين ملهمش مدير حركة طالبين مدن زيادة: وافق على كلها أو جزء منها أو ارفض',
                  'Supervisors without a traffic manager asking for more cities: approve all, some, or reject'),
              onTap: () => _open(const ScopeRequestsInboxScreen()),
            ),
          ),
          const SizedBox(height: 18),
          ScrollFx(
            child: ProfileSectionHeading(title: profileText(context, 'الإشعارات', 'Notifications')),
          ),
          const SizedBox(height: 8),
          ScrollFx(
            child: _MoreEntry(
              icon: Icons.campaign_outlined,
              tint: AppColors.purple,
              background: AppColors.purple.withValues(alpha: 0.1),
              title: profileText(context, 'إشعار لكل المشرفين', 'Notify all supervisors'),
              subtitle: profileText(context, 'تعميم يوصل لكل المشرفين النشطين أو لمشرف واحد',
                  'A notice to every active supervisor or to one'),
              onTap: _showSupervisorBroadcast,
            ),
          ),
        ],
      ),
    );
  }
}

/// The management card that was in the profile, with an icon on a colored
/// background for each tool.
class _MoreEntry extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color background;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Waiting items shown as a badge; 0 shows a muted "nothing waiting", null nothing.
  final int? count;

  const _MoreEntry({
    required this.icon,
    required this.tint,
    required this.background,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.surfaceHighlight),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: MotionIcon(icon, color: tint, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                ]),
              ),
              if (count != null) ...[
                const SizedBox(width: 7),
                _CountBadge(count: count!),
              ],
              const SizedBox(width: 7),
              MotionIcon(Icons.arrow_back_ios_new, size: 13, color: AppColors.textSecondary),
            ]),
          ),
        ),
      );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final empty = count == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: empty ? AppColors.surfaceHighlight : AppColors.danger,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        empty ? profileText(context, 'مفيش', 'None') : '$count',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: empty ? AppColors.textSecondary : Colors.white,
        ),
      ),
    );
  }
}
