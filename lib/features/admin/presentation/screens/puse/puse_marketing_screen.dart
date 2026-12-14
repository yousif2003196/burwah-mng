import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_coupons_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_free_delivery_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';
import 'package:barwah_app/features/products/presentation/screens/vip_banners_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';

/// PUSE — التسويق (المرحلة 6): كله على شاشات حقيقية موجودة بصلاحية الأدمن:
/// بانرات VIP (`api/VipBanner`: إضافة / تعديل / إيقاف / حذف)، ترويج الإعلانات وباقات VIP، وطلبات حذف VIP.
/// الخصومات: كوبونات الخصم والتوصيل المجاني (`api/Admin/coupons`, `api/Admin/free-delivery`).
class PuseMarketingScreen extends StatelessWidget {
  const PuseMarketingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'التسويق والبانرات', en: 'Marketing & banners')),
      body: AdminPage(children: [
        AdminListRow(
          icon: Icons.view_carousel_outlined,
          color: AppColors.info,
          title: adminText(context, ar: 'بانرات VIP', en: 'VIP banners'),
          subtitle: adminText(context,
              ar: 'صورة وعنوان وعرض ونسبة خصم وتاريخ انتهاء، والترتيب والإيقاف والحذف',
              en: 'Image, title, offer, discount and end date; order, pause and delete'),
          onTap: () => pushAdminPage(context, const VipBannersScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.campaign_outlined,
          color: AppColors.purple,
          title: adminText(context, ar: 'ترويج الإعلانات وباقات VIP', en: 'Ad promotion & VIP plans'),
          subtitle: adminText(context, ar: 'الإعلانات الممولة وطلباتها', en: 'Sponsored ads and their requests'),
          onTap: () => pushAdminSubPage(context, (ar: 'ترويج الإعلانات', en: 'Ad promotion'), const PromotionsTab()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.delete_sweep_outlined,
          color: AppColors.warning,
          title: adminText(context, ar: 'طلبات حذف إعلانات VIP', en: 'VIP ad deletion requests'),
          subtitle: adminText(context, ar: 'مع رجوع باقي الباقة عن طريق المالية', en: 'With the remaining plan refunded via finance'),
          onTap: () => pushAdminSubPage(
              context, (ar: 'طلبات حذف VIP', en: 'VIP deletions'), const PromotionsTab(initialDeletions: true)),
        ),
        const SizedBox(height: 14),
        AdminSectionTitle(icon: Icons.local_offer_outlined, title: adminText(context, ar: 'الخصومات', en: 'Discounts')),
        AdminListRow(
          icon: Icons.confirmation_number_outlined,
          color: AppColors.successDark,
          title: adminText(context, ar: 'كوبونات الخصم', en: 'Discount coupons'),
          subtitle: adminText(context,
              ar: 'نسبة أو مبلغ، حد أدنى، مرات ومدة، تاجر أو قسم، وعلى حساب التطبيق أو التاجر',
              en: 'Percent or amount, minimum, uses and dates, merchant or category, paid by the app or the merchant'),
          onTap: () => pushAdminPage(context, const PuseCouponsScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.local_shipping_outlined,
          color: AppColors.info,
          title: adminText(context, ar: 'التوصيل المجاني', en: 'Free delivery'),
          subtitle: adminText(context,
              ar: 'لكل الطلبات أو لأول كام طلب لليوزر الجديد، وعلى حساب التطبيق أو التاجر',
              en: "For every order or a new user's first orders, paid by the app or the merchant"),
          onTap: () => pushAdminPage(context, const PuseFreeDeliveryScreen()),
        ),
      ]),
    );
  }
}
