import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';
import 'package:barwah_app/features/products/presentation/screens/vip_banners_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';

/// PUSE — التسويق (المرحلة 6): كله على شاشات حقيقية موجودة بصلاحية الأدمن:
/// بانرات VIP (`api/VipBanner`: إضافة / تعديل / إيقاف / حذف)، ترويج الإعلانات وباقات VIP، وطلبات حذف VIP.
/// الكوبونات مفيش ليها نظام في الباك إند (ولا في الدفع)، فمش ظاهرة كأنها شغالة.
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
        AdminInfoBox(
          icon: Icons.confirmation_number_outlined,
          tone: AdminTone.warning,
          title: adminText(context, ar: 'الكوبونات', en: 'Coupons'),
          body: adminText(context,
              ar: 'مفيش نظام كوبونات في السيرفر ولا في خطوة الدفع دلوقتي. عمله محتاج جدول كوبونات + تطبيقه في الدفع '
                  '(نسبة/مبلغ، حد أدنى، تاريخ، عدد مرات) + إظهاره في تطبيق المستخدم، وده محتاج قرارك.',
              en: 'There is no coupon system on the server or at checkout yet. Building it needs a coupons table, '
                  'checkout support and the user app; that needs your decision.'),
        ),
      ]),
    );
  }
}
