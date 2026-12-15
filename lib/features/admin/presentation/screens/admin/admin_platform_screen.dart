import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_cash_blocked_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_promoted_notification_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_platform_hubs.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_products_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_users_directory_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_catalog_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_customers_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_logistics_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_marketing_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_merchants_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_tickets_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_user_broadcast_sheet.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';

/// تاب «المنصة»: كل محتوى تطبيق المستخدم من غير نطاق.
/// المنتجات · الخدمات · التجار · إعلانات المستخدمين · المناديب ووصلني · المستخدمين،
/// كل واحد بيفتح شاشات المشرف نفسها (نفس الـ datasource والأزرار) بصلاحية الأدمن،
/// والمستخدمين من `api/Admin/users`. تحتها أدوات المستخدمين وشاشات السوق (PUSE).
class AdminPlatformScreen extends StatefulWidget {
  /// يفتح قسم مشرف كامل «بصلاحية المشرف» (من جوه صفحة كل قسم).

  const AdminPlatformScreen({super.key});

  @override
  State<AdminPlatformScreen> createState() => _AdminPlatformScreenState();
}

class _AdminPlatformScreenState extends State<AdminPlatformScreen> {
  late final _users = RemoteCubit<AdminUsersStats>(AdminUsersApi(sl<OpsApi>()).stats)..load();
  late final _products = RemoteCubit<ProductsStats>(sl<ProductsUnifiedApi>().stats)..load();

  @override
  void dispose() {
    _users.close();
    _products.close();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([_users.load(), _products.load()]);

  /// بيرجع والأرقام بتتحدث (ممكن يكون قبل أو رفض حاجة).
  Future<void> _open(Future<void> Function() open) async {
    await open();
    if (mounted) await _refresh();
  }

  Future<void> _showUserBroadcast(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HeadSupervisorUserBroadcastSheet(),
    );
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: AdminPage(
        children: [
          _Summary(users: _users, products: _products),
          AdminSectionTitle(
            icon: Icons.layers_outlined,
            title: adminText(context, ar: 'محتوى التطبيق', en: 'App content'),
          ),
          _AreaGrid(areas: [
            _Area(
              icon: Icons.inventory_2_outlined,
              color: AppColors.info,
              title: (ar: 'المنتجات', en: 'Products'),
              hint: (ar: 'جديد ومستعمل + الناشر', en: 'New, used + publisher'),
              badge: _products,
              onTap: () => _open(() => pushAdminPage(context, const AdminProductsScreen())),
            ),
            _Area(
              icon: Icons.home_repair_service_outlined,
              color: AppColors.purple,
              title: (ar: 'الخدمات', en: 'Services'),
              hint: (ar: 'الطلبات ومقدمي الخدمة', en: 'Requests and providers'),
              onTap: () => _open(() => AdminPlatformHub.push(context, adminServicesHub())),
            ),
            _Area(
              icon: Icons.storefront_outlined,
              color: AppColors.successDark,
              title: (ar: 'التجار', en: 'Merchants'),
              hint: (ar: 'القبول والتعليق والمنتجات', en: 'Approval, suspension, products'),
              onTap: () => _open(() => AdminPlatformHub.push(context, adminMerchantsHub())),
            ),
            _Area(
              icon: Icons.campaign_outlined,
              color: AppColors.warning,
              title: (ar: 'إعلانات المستخدمين', en: 'User ads'),
              hint: (ar: 'الإلغاء والتعليق والترويج', en: 'Cancel, hold, promotions'),
              onTap: () => _open(() => AdminPlatformHub.push(context, adminUserAdsHub())),
            ),
            _Area(
              icon: Icons.delivery_dining_outlined,
              color: AppColors.danger,
              title: (ar: 'المناديب ووصلني', en: 'Couriers & Wasalny'),
              hint: (ar: 'التسجيلات والرحلات والمتابعة', en: 'Registrations, trips, tracking'),
              onTap: () => _open(() => AdminPlatformHub.push(context, adminCouriersHub())),
            ),
            _Area(
              icon: Icons.people_alt_outlined,
              color: AppColors.infoDark,
              title: (ar: 'المستخدمين', en: 'Users'),
              hint: (ar: 'الأسماء والإيميلات والتواصل', en: 'Names, emails, contact'),
              onTap: () => _open(() => pushAdminPage(context, const AdminUsersDirectoryScreen())),
            ),
          ]),
          AdminSectionTitle(
            icon: Icons.people_alt_outlined,
            title: adminText(context, ar: 'أدوات المستخدمين', en: 'User tools'),
          ),
          AdminListRow(
            icon: Icons.notifications_active_outlined,
            color: AppColors.danger,
            title: adminText(context, ar: 'إشعار لمستخدمين التطبيق', en: 'Notify app users'),
            subtitle: adminText(context,
                ar: 'لكل المستخدمين أو العملاء أو التجار أو الكباتن، ولكل المحافظات أو لنطاق (محافظة ومدن) (للأدمن بس)',
                en: 'Everyone, customers, merchants or captains (admin only)'),
            onTap: () => _showUserBroadcast(context),
          ),
          const SizedBox(height: 8),
          AdminListRow(
            icon: Icons.local_fire_department_outlined,
            color: AppColors.warning,
            title: adminText(context, ar: 'الإشعار المروج', en: 'Promoted notification'),
            subtitle: adminText(context,
                ar: 'روّج لصنف من منيو تاجر أو لإعلان مستخدم بإشعار لكل المستخدمين أو لنطاق معيّن',
                en: 'Promote a merchant product or a user ad to everyone or to one area'),
            onTap: () => pushAdminPage(context, const AdminPromotedNotificationScreen()),
          ),
          const SizedBox(height: 8),
          AdminListRow(
            icon: Icons.lock_person_outlined,
            color: AppColors.warning,
            title: adminText(context, ar: 'حسابات الكاش المقفول', en: 'Cash-locked accounts'),
            subtitle: adminText(context,
                ar: 'عملاء اتقفل عليهم الدفع عند الاستلام بسبب طلب ماتستلمش، وفك القفل',
                en: 'Customers locked out of cash after a not-received order; unlock them'),
            onTap: () => _open(() => pushAdminPage(context, const AdminCashBlockedScreen())),
          ),
          AdminSectionTitle(
            icon: Icons.storefront_outlined,
            title: adminText(context, ar: 'السوق', en: 'Market'),
          ),
          for (final row in _marketRows(context)) ...[
            AdminListRow(
              icon: row.$1,
              color: row.$2,
              title: row.$3.of(context),
              subtitle: row.$4.of(context),
              onTap: row.$5,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  /// شاشات PUSE (مربوطة بالسيرفر من المرحلة 6).
  List<(IconData, Color, Bi, Bi, VoidCallback)> _marketRows(BuildContext context) => [
        (
          Icons.account_balance_wallet_outlined,
          AppColors.successDark,
          (ar: 'التجار والمحافظ', en: 'Merchants & wallets'),
          (ar: 'أرصدة المحافظ والسحوبات وإعدادات السحب والتجميد', en: 'Wallet balances, withdrawals, settings and freezing'),
          () => pushAdminSubPage(context, (ar: 'التجار والمحافظ', en: 'Merchants & wallets'), const PuseMerchantsScreen()),
        ),
        (
          Icons.inventory_2_outlined,
          AppColors.info,
          (ar: 'الكتالوج', en: 'Catalog'),
          (ar: 'الأقسام والأقسام الفرعية وخيارات الخدمات', en: 'Sections, sub-sections and service options'),
          () => pushAdminSubPage(context, (ar: 'الكتالوج', en: 'Catalog'), const PuseCatalogScreen()),
        ),
        (
          Icons.people_outline,
          AppColors.purple,
          (ar: 'العملاء والتقييمات', en: 'Customers & reviews'),
          (ar: 'أرقام العملاء ومراجعة وحذف التقييمات', en: 'Customer numbers and review moderation'),
          () => pushAdminSubPage(
              context, (ar: 'العملاء والتقييمات', en: 'Customers & reviews'), const PuseCustomersScreen()),
        ),
        (
          Icons.local_shipping_outlined,
          AppColors.info,
          (ar: 'التوصيل', en: 'Delivery'),
          (ar: 'الخريطة الحية والنطاقات وسعر التوصيل', en: 'Live map, zones and delivery price'),
          () => pushAdminPage(context, const PuseLogisticsScreen()),
        ),
        (
          Icons.local_offer_outlined,
          AppColors.warning,
          (ar: 'التسويق والخصومات', en: 'Marketing & discounts'),
          (ar: 'كوبونات الخصم، التوصيل المجاني، بانرات VIP وترويج الإعلانات', en: 'Coupons, free delivery, VIP banners and ad promotion'),
          () => pushAdminPage(context, const PuseMarketingScreen()),
        ),
        (
          Icons.support_agent_outlined,
          AppColors.success,
          (ar: 'تذاكر الدعم الفني', en: 'Support tickets'),
          (ar: 'كل التذاكر: رد، إغلاق، وتوزيع على الأقسام', en: 'All tickets: reply, close and route'),
          () => pushAdminPage(context, const PuseTicketsScreen()),
        ),
      ];
}

/// أرقام فوق التاب: المستخدمين والمنتجات المستنية.
class _Summary extends StatelessWidget {
  const _Summary({required this.users, required this.products});

  final RemoteCubit<AdminUsersStats> users;
  final RemoteCubit<ProductsStats> products;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<AdminUsersStats>, RemoteState<AdminUsersStats>>(
      bloc: users,
      builder: (context, _) => BlocBuilder<RemoteCubit<ProductsStats>, RemoteState<ProductsStats>>(
        bloc: products,
        builder: (context, _) {
          final u = users.data;
          final p = products.data;
          String n(int? v) => v == null ? '—' : '$v';
          return AdminStatGrid(cards: [
            AdminStatCard(
              icon: Icons.people_alt_outlined,
              label: adminText(context, ar: 'المستخدمين', en: 'Users'),
              value: n(u?.total),
              color: AppColors.info,
              note: u == null ? null : adminText(context, ar: '+${u.newToday} النهارده', en: '+${u.newToday} today'),
            ),
            AdminStatCard(
              icon: Icons.storefront_outlined,
              label: adminText(context, ar: 'التجار', en: 'Merchants'),
              value: n(u?.merchants),
              color: AppColors.successDark,
            ),
            AdminStatCard(
              icon: Icons.delivery_dining_outlined,
              label: adminText(context, ar: 'المناديب', en: 'Couriers'),
              value: n(u?.couriers),
              color: AppColors.danger,
            ),
            AdminStatCard(
              icon: Icons.pending_actions_outlined,
              label: adminText(context, ar: 'منتجات مستنية مراجعة', en: 'Products awaiting review'),
              value: n(p?.pending.all),
              color: AppColors.warning,
              note: p == null || p.late == 0
                  ? null
                  : adminText(context, ar: '${p.late} متأخر', en: '${p.late} late'),
            ),
          ]);
        },
      ),
    );
  }
}

class _Area {
  final IconData icon;
  final Color color;
  final Bi title;
  final Bi hint;
  final RemoteCubit<ProductsStats>? badge;
  final VoidCallback onTap;

  const _Area({
    required this.icon,
    required this.color,
    required this.title,
    required this.hint,
    required this.onTap,
    this.badge,
  });
}

/// كروت الأقسام الستة في شبكة من عمودين.
class _AreaGrid extends StatelessWidget {
  const _AreaGrid({required this.areas});
  final List<_Area> areas;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < areas.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _AreaCard(area: areas[i])),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < areas.length ? _AreaCard(area: areas[i + 1]) : const SizedBox.shrink()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({required this.area});
  final _Area area;

  @override
  Widget build(BuildContext context) {
    final icon = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: area.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(area.icon, size: 22, color: area.color),
    );
    final badge = area.badge;
    return AdminCard(
      onTap: area.onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (badge == null)
            icon
          else
            BlocBuilder<RemoteCubit<ProductsStats>, RemoteState<ProductsStats>>(
              bloc: badge,
              builder: (context, _) {
                final count = badge.data?.reviewBadge ?? 0;
                return Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  child: icon,
                );
              },
            ),
          const SizedBox(height: 10),
          Text(
            area.title.of(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.ink),
          ),
          const SizedBox(height: 2),
          Text(
            area.hint.of(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
