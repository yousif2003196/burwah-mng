import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/auth/domain/entities/app_section.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

/// Opens a page that was built to live inside the admin tabs (no Scaffold of
/// its own) as a full screen with a back bar.
Future<void> pushAdminSubPage(BuildContext context, Bi title, Widget body) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0.5,
          title: Text(
            title.of(routeContext),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: body,
      ),
    ),
  );
}

/// Opens a page that already has its own Scaffold.
Future<void> pushAdminPage(BuildContext context, Widget page) {
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}

/// Icon, title and hint of a supervisor section, as the admin sees it when
/// opening the section "as the supervisor".
(IconData, String, String) adminSectionInfo(
  BuildContext context,
  AppSection section,
) {
  final l10n = AppLocalizations.of(context)!;
  return switch (section) {
    AppSection.adminDashboard => (
        Icons.admin_panel_settings_outlined,
        l10n.sectionAdminDashboard,
        l10n.sectionAdminDashboardHint,
      ),
    AppSection.adsReview => (
        Icons.fact_check_outlined,
        l10n.sectionAdsReview,
        l10n.sectionAdsReviewHint,
      ),
    AppSection.merchants => (
        Icons.storefront_outlined,
        l10n.sectionMerchants,
        l10n.sectionMerchantsHint,
      ),
    AppSection.serviceRequests => (
        Icons.home_repair_service_outlined,
        l10n.sectionServiceRequests,
        l10n.sectionServiceRequestsHint,
      ),
    AppSection.usedGoods => (
        Icons.recycling,
        l10n.sectionUsedGoods,
        l10n.sectionUsedGoodsHint,
      ),
    AppSection.finance => (
        Icons.account_balance_wallet_outlined,
        l10n.sectionFinance,
        l10n.sectionFinanceHint,
      ),
    AppSection.headOfSupervisors => (
        Icons.supervisor_account_outlined,
        l10n.sectionHeadOfSupervisors,
        l10n.sectionHeadOfSupervisorsHint,
      ),
    AppSection.couriers => (
        Icons.delivery_dining_outlined,
        adminText(context, ar: 'مشرف المناديب', en: 'Couriers supervisor'),
        adminText(
          context,
          ar: 'طلبات الانضمام، المتابعة اللحظية، الإسناد والعهدة',
          en: 'Join requests, live tracking, assignment and cash custody',
        ),
      ),
    AppSection.traffic => (
        Icons.alt_route_outlined,
        adminText(context, ar: 'مدير الحركة', en: 'Traffic manager'),
        adminText(
          context,
          ar: 'المشرفين اللي تحته، كل الطلبات، الشكاوى ومجرى العمل',
          en: 'His supervisors, all requests, complaints and workflow',
        ),
      ),
    AppSection.wasalnyRides => (
        Icons.local_taxi_outlined,
        adminText(context, ar: 'مشرف وصلني', en: 'Wasalny supervisor'),
        adminText(
          context,
          ar: 'طلبات وصلني ومشوار المطار، ومقدمي خدمة وصلني',
          en: 'Wasalny and airport trip requests, and Wasalny providers',
        ),
      ),
    AppSection.productsUnified => (
        Icons.inventory_2_outlined,
        adminText(context, ar: 'مشرف المنتجات', en: 'Products supervisor'),
        adminText(context,
            ar: 'المنتجات الجديدة والمستعملة', en: 'New and used products'),
      ),
  };
}
