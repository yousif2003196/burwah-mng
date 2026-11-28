import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_collection_view.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

class PuseBackupScreen extends StatelessWidget {
  const PuseBackupScreen({super.key});

  static const _items = <AdminItem>[
    AdminItem(
      title: (ar: 'نسخة احتياطية - قاعدة البيانات', en: 'Backup - database'),
      subtitle: (ar: 'اليوم 02:00 ص • 2.4 GB', en: 'Today 2:00 AM • 2.4 GB'),
      icon: Icons.backup_outlined,
      tone: AdminTone.success,
      status: (ar: 'نسخة', en: 'Backup'),
      group: 1,
      details: [((ar: 'الحالة', en: 'Status'), (ar: 'ناجحة', en: 'Succeeded'))],
    ),
    AdminItem(
      title: (ar: 'نسخة احتياطية - ملفات الوسائط', en: 'Backup - media files'),
      subtitle: (ar: 'أمس 02:00 ص • 11 GB', en: 'Yesterday 2:00 AM • 11 GB'),
      icon: Icons.backup_outlined,
      tone: AdminTone.success,
      status: (ar: 'نسخة', en: 'Backup'),
      group: 1,
    ),
    AdminItem(
      title: (ar: 'محاولة دخول غير مصرح بها', en: 'Unauthorized login attempt'),
      subtitle: (ar: 'اليوم 03:12 ص • 5 محاولات • IP 41.x.x.x', en: 'Today 3:12 AM • 5 attempts • IP 41.x.x.x'),
      icon: Icons.gpp_maybe_outlined,
      tone: AdminTone.danger,
      status: (ar: 'محظورة', en: 'Blocked'),
      group: 2,
      details: [((ar: 'الحساب المستهدف', en: 'Target'), (ar: 'حساب أدمن', en: 'Admin account'))],
    ),
    AdminItem(
      title: (ar: 'محاولات دخول فاشلة - مشرف', en: 'Failed logins - supervisor'),
      subtitle: (ar: 'أمس 11:40 م • 3 محاولات', en: 'Yesterday 11:40 PM • 3 attempts'),
      icon: Icons.warning_amber_rounded,
      tone: AdminTone.warning,
      status: (ar: 'مراقبة', en: 'Watch'),
      group: 2,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'النسخ الاحتياطي والأمان', en: 'Backup & security')),
      body: AdminCollectionView(
        header: [
          AdminStatGrid(cards: [
            AdminStatCard(icon: Icons.backup_outlined, label: adminText(context, ar: 'آخر نسخة', en: 'Last backup'), value: '02:00', color: AppColors.success),
            AdminStatCard(icon: Icons.gpp_maybe_outlined, label: adminText(context, ar: 'محاولات مشبوهة اليوم', en: 'Suspicious attempts today'), value: '8', color: AppColors.danger),
          ]),
          const SizedBox(height: 12),
          puseBigButton(
            context,
            Icons.cloud_upload_outlined,
            (ar: 'إنشاء نسخة احتياطية الآن', en: 'Create a backup now'),
            () => puseDemoToast(context, 'بدأ إنشاء النسخة الاحتياطية (تجريبي)', 'Backup started (demo)'),
          ),
        ],
        searchHint: (ar: 'ابحث في السجل', en: 'Search the log'),
        filters: const [
          (ar: 'الكل', en: 'All'),
          (ar: 'النسخ الاحتياطية', en: 'Backups'),
          (ar: 'محاولات الدخول', en: 'Login attempts'),
        ],
        listTitle: (ar: 'سجل الأمان', en: 'Security log'),
        listIcon: Icons.security_outlined,
        items: _items,
      ),
    );
  }
}
