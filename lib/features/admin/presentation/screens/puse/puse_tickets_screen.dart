import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_collection_view.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

class PuseTicketsScreen extends StatelessWidget {
  const PuseTicketsScreen({super.key});

  static const _items = <AdminItem>[
    AdminItem(
      title: (ar: 'لم يصلني الطلب #ORD-77011', en: "My order didn't arrive #ORD-77011"),
      subtitle: (ar: 'عميل • قبل 12 دقيقة', en: 'Customer • 12 min ago'),
      icon: Icons.person_outline,
      tone: AdminTone.danger,
      status: (ar: 'جديدة', en: 'New'),
      group: 1,
      details: [((ar: 'المصدر', en: 'Source'), (ar: 'عميل', en: 'Customer'))],
    ),
    AdminItem(
      title: (ar: 'تأخر تسوية رصيدي', en: 'My settlement is delayed'),
      subtitle: (ar: 'تاجر • متجر الأمل • قبل ساعة', en: 'Merchant • Al Amal • 1 h ago'),
      icon: Icons.storefront_outlined,
      tone: AdminTone.warning,
      status: (ar: 'جديدة', en: 'New'),
      group: 1,
      details: [((ar: 'المصدر', en: 'Source'), (ar: 'تاجر', en: 'Merchant'))],
    ),
    AdminItem(
      title: (ar: 'مشكلة في تطبيق المندوب', en: 'Courier app issue'),
      subtitle: (ar: 'مندوب • موزّعة على مشرف الخدمات', en: 'Courier • assigned to Services supervisor'),
      icon: Icons.two_wheeler_outlined,
      tone: AdminTone.info,
      status: (ar: 'موزّعة', en: 'Assigned'),
      group: 2,
    ),
    AdminItem(
      title: (ar: 'استفسار عن العمولة', en: 'Commission inquiry'),
      subtitle: (ar: 'تاجر • أُغلقت', en: 'Merchant • closed'),
      icon: Icons.check_circle_outline,
      tone: AdminTone.success,
      status: (ar: 'مغلقة', en: 'Closed'),
      group: 3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'تذاكر الدعم الفني', en: 'Support tickets')),
      body: AdminCollectionView(
        searchHint: (ar: 'ابحث في التذاكر', en: 'Search tickets'),
        filters: const [
          (ar: 'الكل', en: 'All'),
          (ar: 'جديدة', en: 'New'),
          (ar: 'موزّعة', en: 'Assigned'),
          (ar: 'مغلقة', en: 'Closed'),
        ],
        listTitle: (ar: 'البلاغات والشكاوى', en: 'Reports & complaints'),
        listIcon: Icons.support_agent_outlined,
        items: _items,
        actions: [
          AdminAction(
            label: (ar: 'توزيع على المشرفين', en: 'Assign to supervisors'),
            toast: (ar: 'تم توزيع التذكرة على فريق المشرفين (تجريبي)', en: 'Ticket assigned to the supervisors team (demo)'),
          ),
          AdminAction(
            label: (ar: 'إغلاق', en: 'Close'),
            toast: (ar: 'تم إغلاق التذكرة (تجريبي)', en: 'Ticket closed (demo)'),
            color: AppColors.success,
            outlined: true,
          ),
        ],
      ),
    );
  }
}
