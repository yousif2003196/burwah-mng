import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_products_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/assign_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applications_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_tickets_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/delivery_disputes_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/expiring_documents_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/live_map_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_cubit.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_registration_review_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchants_dashboard_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/vip_banners_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/provider_applications_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_complaints_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_providers_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_requests_review_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_providers_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_rides_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_location_requests_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_store_name_requests_screen.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_requests_inbox_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_all_requests_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_audit_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_broadcast_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_complaints_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_couriers_supervisors_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_decisions_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_flow_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/admin_tm_overview_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_merchants_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisors_screen.dart';

/// سطر في صفحة قسم من أقسام المنصة: بيفتح شاشة المشرف نفسها (نفس الكروت والأزرار
/// والـ datasource)، والأدمن مش متقيد بنطاق في `SupervisorDataScope` فبيشوف كل المحافظات.
class AdminHubEntry {
  final IconData icon;
  final Color color;
  final Bi title;
  final Bi hint;

  /// شاشة من غير Scaffold خاص بيها (كانت تاب جوه shell المشرف): بتتفتح بشريط رجوع.
  final Widget Function()? body;

  /// شاشة بالـ Scaffold والشريط بتوعها.
  final Widget Function()? page;

  const AdminHubEntry({
    required this.icon,
    required this.color,
    required this.title,
    required this.hint,
    this.body,
    this.page,
  });

  Future<void> open(BuildContext context) => body != null
      ? pushAdminSubPage(context, title, body!())
      : pushAdminPage(context, page!());
}

/// مجموعة سطور تحت عنوان.
class AdminHubGroup {
  final Bi title;
  final IconData icon;
  final List<AdminHubEntry> entries;
  const AdminHubGroup({required this.title, required this.icon, required this.entries});
}

/// صفحة قسم من أقسام المنصة (الخدمات، التجار، الإعلانات، المناديب ووصلني).
class AdminPlatformHub extends StatelessWidget {
  const AdminPlatformHub({
    super.key,
    required this.title,
    required this.note,
    required this.groups,
  });

  final Bi title;
  final Bi note;
  final List<AdminHubGroup> groups;

  static Future<void> push(BuildContext context, AdminPlatformHub hub) =>
      pushAdminSubPage(context, hub.title, hub);

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      children: [
        AdminCard(
          color: AppColors.infoLight,
          borderColor: AppColors.info.withValues(alpha: 0.25),
          padding: const EdgeInsets.all(12),
          child: Text(
            note.of(context),
            style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.infoDark),
          ),
        ),
        for (final group in groups) ...[
          AdminSectionTitle(icon: group.icon, title: group.title.of(context)),
          for (final entry in group.entries) ...[
            AdminListRow(
              icon: entry.icon,
              color: entry.color,
              title: entry.title.of(context),
              subtitle: entry.hint.of(context),
              onTap: () => entry.open(context),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

/// الخدمات (نقطة 2): كل طلبات الخدمات ومقدميها وشكاويها، من غير نطاق.
AdminPlatformHub adminServicesHub() => AdminPlatformHub(
      title: (ar: 'الخدمات', en: 'Services'),
      note: (
        ar: 'كل طلبات الخدمات ومقدمي الخدمة في التطبيق كله. نفس شاشات وأزرار مشرف الخدمات، بس من غير نطاق ومن غير ما تستنى موافقة حد.',
        en: 'Every service request and provider in the app. The services supervisor\'s screens and actions, with no scope and no approvals needed.',
      ),
      groups: [
        AdminHubGroup(
          title: (ar: 'الطلبات', en: 'Requests'),
          icon: Icons.home_repair_service_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.pending_actions_outlined,
              color: AppColors.info,
              title: (ar: 'طلبات الخدمات', en: 'Service requests'),
              hint: (ar: 'المراجعة والقبول والرفض والتعليق لكل الأنواع', en: 'Review, approve, reject and hold, every type'),
              body: () => const ServicesRequestsReviewScreen(),
            ),
            AdminHubEntry(
              icon: Icons.report_problem_outlined,
              color: AppColors.danger,
              title: (ar: 'شكاوى الخدمات', en: 'Service complaints'),
              hint: (ar: 'شكاوى العملاء ومقدمي الخدمة وحلها', en: 'Customer and provider complaints and their resolution'),
              body: () => const ServicesComplaintsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.primaryDark,
              title: (ar: 'توزيع الطلبات على المشرفين', en: 'Distribute requests to supervisors'),
              hint: (
                ar: 'اللي متعلّق عند كل مشرف، وإسناد أي عنصر لأي مشرف تاني من نفس القسم',
                en: 'What waits with each supervisor; assign any item to another supervisor of the department',
              ),
              page: () => const TmPendingWorkScreen(initialType: 'services'),
            ),
          ],
        ),
        AdminHubGroup(
          title: (ar: 'مقدمي الخدمة', en: 'Providers'),
          icon: Icons.engineering_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.person_add_alt_outlined,
              color: AppColors.successDark,
              title: (ar: 'طلبات الانضمام', en: 'Join requests'),
              hint: (ar: 'قبول ورفض مقدمي الخدمة الجداد', en: 'Approve or reject new providers'),
              page: () => const ProviderApplicationsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.groups_outlined,
              color: AppColors.purple,
              title: (ar: 'مقدمي الخدمة', en: 'Service providers'),
              hint: (ar: 'الملفات والتعليق والإيقاف والمهام', en: 'Profiles, suspension and tasks'),
              body: () => const ServicesProvidersScreen(),
            ),
          ],
        ),
      ],
    );

/// التجار (نقطة 3): الطلبات والقبول والرفض والتعليق، ومنتجات التجار.
AdminPlatformHub adminMerchantsHub() => AdminPlatformHub(
      title: (ar: 'التجار', en: 'Merchants'),
      note: (
        ar: 'كل تجار التطبيق: طلبات التسجيل، التجار النشطين والمعلقين، وكل تاجر بيفتح صفحته فيها القبول والرفض والتعليق وإعادة التفعيل ومنتجاته.',
        en: 'Every merchant: registrations, active and suspended stores. Each merchant\'s page has approve, reject, suspend, reactivate and their products.',
      ),
      groups: [
        AdminHubGroup(
          title: (ar: 'التجار', en: 'Merchants'),
          icon: Icons.storefront_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.how_to_reg_outlined,
              color: AppColors.warning,
              title: (ar: 'طلبات تسجيل التجار', en: 'Merchant registrations'),
              hint: (ar: 'قبول ورفض التجار الجداد', en: 'Approve or reject new merchants'),
              body: () => const MerchantRegistrationReviewScreen(),
            ),
            AdminHubEntry(
              icon: Icons.store_mall_directory_outlined,
              color: AppColors.info,
              title: (ar: 'كل التجار', en: 'All merchants'),
              hint: (ar: 'النشطين والمعلقين، التفاصيل والتعليق وإعادة التفعيل', en: 'Active and suspended; details, suspend and reactivate'),
              body: () => BlocProvider(
                create: (_) => sl<MerchantsCubit>()..loadMerchants(),
                child: const MerchantsDashboardScreen(showAppBar: false),
              ),
            ),
            AdminHubEntry(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.primaryDark,
              title: (ar: 'إسناد التجار للمشرفين', en: 'Assign merchants to supervisors'),
              hint: (
                ar: 'مشرف كل تاجر ومدير الحركة بتاعه، ونقل أي تاجر لأي مشرف تجار',
                en: "Each merchant's supervisor and traffic manager; move any merchant to any merchants supervisor",
              ),
              page: () => TmMerchantsScreen(
                startWithAll: true,
                onOpenMerchant: (context, id, name) =>
                    pushAdminPage(context, AdminUserDetailsScreen(userId: id, initialName: name)),
              ),
            ),
            AdminHubEntry(
              icon: Icons.inventory_2_outlined,
              color: AppColors.successDark,
              title: (ar: 'منتجات التجار', en: 'Merchant products'),
              hint: (ar: 'مراجعة منتجات المحلات وإخفاؤها وإظهارها', en: 'Review, hide and show store products'),
              body: () => const AdsManagementScreen(),
            ),
          ],
        ),
      ],
    );

/// إعلانات المستخدمين (نقطة 4): كل الإعلانات + الترويج المدفوع + بانرات VIP.
AdminPlatformHub adminUserAdsHub() => AdminPlatformHub(
      title: (ar: 'إعلانات المستخدمين', en: 'User ads'),
      note: (
        ar: 'إعلانات المستخدمين هي منتجاتهم المنشورة (جديد ومستعمل). من هنا تلغي أو تعلق أو ترفض أي إعلان وتشوف تفاصيله كاملة والناشر، والترويج المدفوع وبانرات VIP.',
        en: 'User ads are their listed products (new and used). Cancel, hold or reject any ad and see its full details and publisher, plus paid promotions and VIP banners.',
      ),
      groups: [
        AdminHubGroup(
          title: (ar: 'الإعلانات', en: 'Ads'),
          icon: Icons.campaign_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.fact_check_outlined,
              color: AppColors.info,
              title: (ar: 'كل الإعلانات', en: 'All ads'),
              hint: (ar: 'المراجعة والأرشيف (مقبول، مرفوض، معلق) والشكاوى', en: 'Review, archive (approved, rejected, held) and complaints'),
              page: () => const AdminProductsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.report_outlined,
              color: AppColors.danger,
              title: (ar: 'بلاغات وشكاوى الإعلانات', en: 'Ad reports and complaints'),
              hint: (ar: 'بلاغات المشترين وشكاوى المزاد', en: 'Buyer reports and auction complaints'),
              page: () => const AdminProductsScreen(initialTab: 3),
            ),
            AdminHubEntry(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.primaryDark,
              title: (ar: 'توزيع الإعلانات على المشرفين', en: 'Distribute ads to supervisors'),
              hint: (
                ar: 'اللي متعلّق عند كل مشرف، وإسناد أي عنصر لأي مشرف تاني من نفس القسم',
                en: 'What waits with each supervisor; assign any item to another supervisor of the department',
              ),
              page: () => const TmPendingWorkScreen(initialType: 'products'),
            ),
          ],
        ),
        AdminHubGroup(
          title: (ar: 'الترويج', en: 'Promotion'),
          icon: Icons.workspace_premium_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.workspace_premium_outlined,
              color: AppColors.warning,
              title: (ar: 'الإعلانات الممولة', en: 'Paid promotions'),
              hint: (ar: 'المستني قرار والطابور والشغال دلوقتي، وتفاصيل كل إعلان ومعلنه',
                  en: 'Awaiting, queued and running, with each ad and its advertiser'),
              body: () => const PromotionsTab(ownerProfile: _advertiserProfile),
            ),
            AdminHubEntry(
              icon: Icons.delete_sweep_outlined,
              color: AppColors.danger,
              title: (ar: 'طلبات حذف إعلانات VIP', en: 'VIP deletion requests'),
              hint: (ar: 'الموافقة مع رد الفلوس أو الرفض', en: 'Approve with refund or reject'),
              body: () => const PromotionsTab(initialDeletions: true, ownerProfile: _advertiserProfile),
            ),
            AdminHubEntry(
              icon: Icons.view_carousel_outlined,
              color: AppColors.purple,
              title: (ar: 'بانرات VIP', en: 'VIP banners'),
              hint: (ar: 'بانرات الصفحة الرئيسية في تطبيق المستخدم', en: 'Home banners in the user app'),
              page: () => const VipBannersScreen(),
            ),
          ],
        ),
      ],
    );

/// المناديب ووصلني (نقطة 5).
AdminPlatformHub adminCouriersHub() => AdminPlatformHub(
      title: (ar: 'المناديب ووصلني', en: 'Couriers & Wasalny'),
      note: (
        ar: 'كل المناديب ورحلات وصلني في كل المحافظات: تسجيلات المناديب، المتابعة الحية، إسناد الطلبات، طلبات الكاش، النزاعات، ورحلات وصلني والمطار.',
        en: 'Every courier and Wasalny ride in every governorate: registrations, live tracking, assignment, cash orders, disputes, Wasalny and airport trips.',
      ),
      groups: [
        AdminHubGroup(
          title: (ar: 'المناديب', en: 'Couriers'),
          icon: Icons.delivery_dining_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.person_add_alt_outlined,
              color: AppColors.successDark,
              title: (ar: 'تسجيلات المناديب', en: 'Courier registrations'),
              hint: (ar: 'قبول ورفض طلبات الانضمام والمستندات', en: 'Approve or reject join requests and documents'),
              body: () => const CourierApplicationsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.primaryDark,
              title: (ar: 'توزيع المناديب على المشرفين', en: 'Distribute couriers to supervisors'),
              hint: (
                ar: 'اللي متعلّق عند كل مشرف، وإسناد أي عنصر لأي مشرف تاني من نفس القسم',
                en: 'What waits with each supervisor; assign any item to another supervisor of the department',
              ),
              page: () => const TmPendingWorkScreen(initialType: 'couriers'),
            ),
            AdminHubEntry(
              icon: Icons.map_outlined,
              color: AppColors.info,
              title: (ar: 'الخريطة الحية', en: 'Live map'),
              hint: (ar: 'أماكن المناديب والطلبات دلوقتي', en: 'Couriers and orders right now'),
              body: () => const LiveMapScreen(),
            ),
            AdminHubEntry(
              icon: Icons.assignment_ind_outlined,
              color: AppColors.purple,
              title: (ar: 'إسناد الطلبات', en: 'Assign orders'),
              hint: (ar: 'إظهار الطلبات للمناديب وإسنادها وإلغاؤها', en: 'Show orders to couriers, assign and cancel'),
              body: () => const AssignScreen(),
            ),
            AdminHubEntry(
              icon: Icons.hourglass_bottom_outlined,
              color: AppColors.warning,
              title: (ar: 'طلبات محدش قبلها', en: 'Orders nobody took'),
              hint: (ar: 'عدّت ساعتين من غير مندوب', en: 'No courier after 2 hours'),
              page: () => const StaleOrdersScreen(),
            ),
            AdminHubEntry(
              icon: Icons.payments_outlined,
              color: AppColors.successDark,
              title: (ar: 'طلبات الكاش', en: 'Cash orders'),
              hint: (ar: 'موافقات الدفع عند الاستلام', en: 'Cash-on-delivery approvals'),
              page: () => const CodApprovalsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.gavel_outlined,
              color: AppColors.danger,
              title: (ar: 'نزاعات التوصيل', en: 'Delivery disputes'),
              hint: (ar: 'حسم نزاعات التسليم', en: 'Resolve delivery disputes'),
              page: () => const DeliveryDisputesScreen(),
            ),
            AdminHubEntry(
              icon: Icons.support_agent_outlined,
              color: AppColors.info,
              title: (ar: 'تذاكر المناديب', en: 'Courier tickets'),
              hint: (ar: 'بلاغات ومشاكل المناديب', en: 'Courier reports and issues'),
              body: () => const CourierTicketsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.badge_outlined,
              color: AppColors.warning,
              title: (ar: 'مستندات قرّبت تخلص', en: 'Expiring documents'),
              hint: (ar: 'رخص وأوراق المناديب', en: 'Courier licenses and papers'),
              page: () => const ExpiringDocumentsScreen(),
            ),
          ],
        ),
        AdminHubGroup(
          title: (ar: 'وصلني', en: 'Wasalny'),
          icon: Icons.local_taxi_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.local_taxi_outlined,
              color: AppColors.info,
              title: (ar: 'رحلات وصلني', en: 'Wasalny rides'),
              hint: (ar: 'كل الطلبات وحالتها، الإلغاء والإسناد لكابتن', en: 'Every request, status, cancellation and captain assignment'),
              body: () => const WasalnyRidesScreen(canAssignCaptain: true),
            ),
            AdminHubEntry(
              icon: Icons.person_add_alt_outlined,
              color: AppColors.successDark,
              title: (ar: 'مقدمي خدمة وصلني', en: 'Wasalny providers'),
              hint: (ar: 'طلبات الانضمام والقبول والرفض', en: 'Join requests, approve and reject'),
              body: () => const WasalnyProvidersScreen(),
            ),
            AdminHubEntry(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.primaryDark,
              title: (ar: 'توزيع طلبات وصلني على المشرفين', en: 'Distribute Wasalny to supervisors'),
              hint: (
                ar: 'اللي متعلّق عند كل مشرف، وإسناد أي عنصر لأي مشرف تاني من نفس القسم',
                en: 'What waits with each supervisor; assign any item to another supervisor of the department',
              ),
              page: () => const TmPendingWorkScreen(initialType: 'wasalny'),
            ),
          ],
        ),
      ],
    );

/// مديرين الحركة: شغلهم كله جوه حساب الأدمن (بدل ما الأدمن يفتح حساب مدير الحركة
/// «كأنه هو»): الرئيسية، المشرفين، الطلبات، الشكاوى، والمتابعة والسجل. نفس البيانات
/// اللي السيرفر بيرجّعها للأدمن (كل المديرين)، من غير بروفايل مدير الحركة ولا تسجيل خروجه.
AdminPlatformHub adminTrafficHub() => AdminPlatformHub(
      title: (ar: 'شغل مديرين الحركة', en: 'Traffic managers work'),
      note: (
        ar: 'متابعة كل مديرين الحركة ومشرفينهم من حسابك: الطلبات والشكاوى والقرارات وسير العمل والسجل الرقابي.',
        en: 'Follow every traffic manager and their supervisors from your account: requests, complaints, decisions, workflow and audit.',
      ),
      groups: [
        AdminHubGroup(
          title: (ar: 'المتابعة', en: 'Follow-up'),
          icon: Icons.alt_route_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.dashboard_outlined,
              color: AppColors.info,
              title: (ar: 'نظرة عامة', en: 'Overview'),
              hint: (ar: 'فلوتشارت كل مديرين الحركة وسير الشغل', en: 'All managers in one workflow chart'),
              body: () => const AdminTmOverviewScreen(),
            ),
            AdminHubEntry(
              icon: Icons.groups_2_outlined,
              color: AppColors.primaryDark,
              title: (ar: 'المشرفين', en: 'Supervisors'),
              hint: (ar: 'مشرفين مديرين الحركة ومدنهم', en: "Managers' supervisors and their cities"),
              body: () => const TmSupervisorsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.inbox_outlined,
              color: AppColors.warning,
              title: (ar: 'كل الطلبات', en: 'All requests'),
              hint: (ar: 'الطلبات المرفوعة لمديرين الحركة', en: 'Requests raised to traffic managers'),
              body: () => const TmAllRequestsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.report_problem_outlined,
              color: AppColors.danger,
              title: (ar: 'الشكاوى', en: 'Complaints'),
              hint: (ar: 'شكاوى التجار والمناديب على المشرفين', en: 'Complaints about supervisors'),
              body: () => const TmComplaintsScreen(),
            ),
          ],
        ),
        AdminHubGroup(
          title: (ar: 'القرارات والسجل', en: 'Decisions & log'),
          icon: Icons.policy_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.assessment_outlined,
              color: AppColors.info,
              title: (ar: 'شغل المشرفين', en: "Supervisors' work"),
              hint: (ar: 'المتعلّق عند كل مشرف وتقاريره', en: 'Pending work per supervisor'),
              page: () => const TmPendingWorkScreen(),
            ),
            AdminHubEntry(
              icon: Icons.timeline_outlined,
              color: AppColors.purple,
              title: (ar: 'نشاط المشرفين', en: "Supervisors' activity"),
              hint: (ar: 'كل القرارات', en: 'Every decision'),
              page: () => const TmActivityScreen(),
            ),
            AdminHubEntry(
              icon: Icons.fact_check_outlined,
              color: AppColors.warning,
              title: (ar: 'المعلّق والمرفوض', en: 'Held & rejected'),
              hint: (ar: 'قرارات المشرفين المستنية مدير الحركة', en: 'Waiting for the traffic manager'),
              page: () => const TmDecisionsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.account_tree_outlined,
              color: AppColors.successDark,
              title: (ar: 'مجرى سير العمل', en: 'Workflow'),
              hint: (ar: 'الطلب ماشي فين ومستني مين', en: 'Where each request is'),
              page: () => const TmFlowScreen(),
            ),
            AdminHubEntry(
              icon: Icons.policy_outlined,
              color: AppColors.textSecondary,
              title: (ar: 'السجل الرقابي', en: 'Audit log'),
              hint: (ar: 'كل إجراء مين عمله وإمتى', en: 'Who did what and when'),
              page: () => const TmAuditScreen(),
            ),
          ],
        ),
        AdminHubGroup(
          title: (ar: 'التوزيع والنطاق', en: 'Distribution & areas'),
          icon: Icons.map_outlined,
          entries: [
            AdminHubEntry(
              icon: Icons.delivery_dining_outlined,
              color: AppColors.info,
              title: (ar: 'مشرفين المناديب', en: 'Couriers supervisors'),
              hint: (ar: 'كل مشرفين المناديب وعملياتهم', en: 'Every couriers supervisor and their work'),
              page: () => const TmCouriersSupervisorsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.storefront_outlined,
              color: AppColors.successDark,
              title: (ar: 'تجار بدون إشراف', en: 'Unassigned merchants'),
              hint: (ar: 'توزيع التجار على المشرفين', en: 'Assign merchants to supervisors'),
              page: () => const TmMerchantsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.add_location_alt_outlined,
              color: AppColors.purple,
              title: (ar: 'طلبات توسيع النطاق', en: 'Area expansion requests'),
              hint: (ar: 'مشرفين طالبين مدن زيادة', en: 'Supervisors asking for more cities'),
              page: () => const ScopeRequestsInboxScreen(),
            ),
            AdminHubEntry(
              icon: Icons.edit_location_alt_outlined,
              color: AppColors.warning,
              title: (ar: 'طلبات تغيير عنوان المحلات', en: 'Shop address changes'),
              hint: (ar: 'مراجعة العنوان الجديد', en: 'Review the new address'),
              page: () => const MerchantLocationRequestsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.drive_file_rename_outline_rounded,
              color: AppColors.warning,
              title: (ar: 'طلبات تغيير اسم المتاجر', en: 'Store name changes'),
              hint: (ar: 'مراجعة الاسم الجديد', en: 'Review the new name'),
              page: () => const MerchantStoreNameRequestsScreen(),
            ),
            AdminHubEntry(
              icon: Icons.campaign_outlined,
              color: AppColors.danger,
              title: (ar: 'رسائل للمشرفين', en: 'Notify supervisors'),
              hint: (ar: 'إشعار لمشرفين مديرين الحركة', en: "Message the managers' supervisors"),
              page: () => const TmBroadcastScreen(),
            ),
          ],
        ),
      ],
    );

/// ملف المعلن من شاشة الإعلانات الممولة.
Widget _advertiserProfile(int userId, String name) => AdminUserDetailsScreen(userId: userId, initialName: name);
