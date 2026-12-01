import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

class PuseCmsScreen extends StatefulWidget {
  const PuseCmsScreen({super.key});

  @override
  State<PuseCmsScreen> createState() => _PuseCmsScreenState();
}

class _PuseCmsScreenState extends State<PuseCmsScreen> {
  int _tab = 0;
  final _terms = TextEditingController(text: 'شروط الاستخدام الحالية لتطبيق borwah...');
  final _privacy = TextEditingController(text: 'سياسة الخصوصية الحالية لتطبيق borwah...');

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'الشروط والسياسات', en: 'Terms & policies')),
      body: AdminPage(
        children: [
          AdminSegmentedTabs(
            labels: [
              adminText(context, ar: 'شروط الاستخدام', en: 'Terms of use'),
              adminText(context, ar: 'سياسة الخصوصية', en: 'Privacy policy'),
            ],
            icons: const [Icons.description_outlined, Icons.privacy_tip_outlined],
            selected: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _tab == 0 ? _terms : _privacy,
            minLines: 10,
            maxLines: 16,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.cardBorder),
              ),
            ),
          ),
          const SizedBox(height: 12),
          AdminInfoBox(
            icon: Icons.bolt_rounded,
            tone: AdminTone.warning,
            title: adminText(context, ar: 'النشر فوري', en: 'Publishes instantly'),
            body: adminText(context,
                ar: 'أي تعديل يظهر مباشرة داخل التطبيقات بعد الحفظ.',
                en: 'Any change appears in the apps right after saving.'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: AdminPrimaryButton(
              label: adminText(context, ar: 'حفظ ونشر', en: 'Save & publish'),
              onPressed: () => puseDemoToast(context, 'تم النشر (تجريبي)', 'Published (demo)'),
            ),
          ),
        ],
      ),
    );
  }
}
