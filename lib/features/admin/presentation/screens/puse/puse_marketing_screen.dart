import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_collection_view.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

class PuseMarketingScreen extends StatefulWidget {
  const PuseMarketingScreen({super.key});

  @override
  State<PuseMarketingScreen> createState() => _PuseMarketingScreenState();
}

class _PuseMarketingScreenState extends State<PuseMarketingScreen> {
  int _tab = 0;

  static const _coupons = <AdminItem>[
    AdminItem(
      title: (ar: 'WELCOME20', en: 'WELCOME20'),
      subtitle: (ar: 'خصم 20% • حد أدنى 100 ج.م • حتى 30 نوفمبر', en: '20% off • min EGP 100 • until Nov 30'),
      icon: Icons.confirmation_number_outlined,
      tone: AdminTone.success,
      status: (ar: 'فعال', en: 'Active'),
      group: 1,
      details: [((ar: 'الاستخدامات', en: 'Uses'), (ar: '1,240 استخدام', en: '1,240 uses'))],
    ),
    AdminItem(
      title: (ar: 'SAVE50', en: 'SAVE50'),
      subtitle: (ar: 'خصم ثابت 50 ج.م • حد أدنى 300 ج.م', en: 'EGP 50 off • min EGP 300'),
      icon: Icons.confirmation_number_outlined,
      tone: AdminTone.success,
      status: (ar: 'فعال', en: 'Active'),
      group: 1,
    ),
    AdminItem(
      title: (ar: 'EID25', en: 'EID25'),
      subtitle: (ar: 'انتهت الصلاحية', en: 'Expired'),
      icon: Icons.event_busy_outlined,
      tone: AdminTone.neutral,
      status: (ar: 'منتهي', en: 'Expired'),
      group: 2,
    ),
  ];

  static const _banners = <AdminItem>[
    AdminItem(
      title: (ar: 'عروض نهاية الأسبوع', en: 'Weekend offers'),
      subtitle: (ar: 'الترتيب 1 • الصفحة الرئيسية', en: 'Position 1 • Home page'),
      icon: Icons.view_carousel_outlined,
      tone: AdminTone.success,
      status: (ar: 'ظاهر', en: 'Visible'),
      group: 1,
    ),
    AdminItem(
      title: (ar: 'توصيل مجاني للمطاعم', en: 'Free restaurant delivery'),
      subtitle: (ar: 'الترتيب 2 • الصفحة الرئيسية', en: 'Position 2 • Home page'),
      icon: Icons.view_carousel_outlined,
      tone: AdminTone.success,
      status: (ar: 'ظاهر', en: 'Visible'),
      group: 1,
    ),
    AdminItem(
      title: (ar: 'حملة رمضان (مسودة)', en: 'Ramadan campaign (draft)'),
      subtitle: (ar: 'غير منشور', en: 'Unpublished'),
      icon: Icons.drafts_outlined,
      tone: AdminTone.neutral,
      status: (ar: 'مخفي', en: 'Hidden'),
      group: 2,
    ),
  ];

  void _createCoupon() {
    final code = TextEditingController();
    final value = TextEditingController();
    final minOrder = TextEditingController();
    var percent = true;
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(adminText(ctx, ar: 'إنشاء كوبون', en: 'Create coupon'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(controller: code, textDirection: TextDirection.ltr, decoration: deco(adminText(ctx, ar: 'كود الخصم', en: 'Coupon code'))),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(adminText(ctx, ar: 'نسبة %', en: 'Percent %'))),
                    ButtonSegment(value: false, label: Text(adminText(ctx, ar: 'قيمة ثابتة', en: 'Fixed'))),
                  ],
                  selected: {percent},
                  onSelectionChanged: (s) => setSheet(() => percent = s.first),
                ),
                const SizedBox(height: 10),
                TextField(controller: value, keyboardType: TextInputType.number, decoration: deco(adminText(ctx, ar: 'قيمة الخصم', en: 'Discount value'))),
                const SizedBox(height: 10),
                TextField(controller: minOrder, keyboardType: TextInputType.number, decoration: deco(adminText(ctx, ar: 'الحد الأدنى للطلب', en: 'Minimum order'))),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now().add(const Duration(days: 30)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  ),
                  icon: const MotionIcon(Icons.event_outlined),
                  label: Text(adminText(ctx, ar: 'تاريخ انتهاء الصلاحية', en: 'Expiry date')),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: AdminPrimaryButton(
                    label: adminText(ctx, ar: 'حفظ الكوبون', en: 'Save coupon'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      puseDemoToast(context, 'تم إنشاء الكوبون (تجريبي)', 'Coupon created (demo)');
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      code.dispose();
      value.dispose();
      minOrder.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = AdminSegmentedTabs(
      labels: [
        adminText(context, ar: 'الكوبونات', en: 'Coupons'),
        adminText(context, ar: 'البانرات', en: 'Banners'),
      ],
      icons: const [Icons.confirmation_number_outlined, Icons.view_carousel_outlined],
      selected: _tab,
      onChanged: (i) => setState(() => _tab = i),
    );
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'التسويق والعروض', en: 'Marketing & promotions')),
      body: _tab == 0
          ? AdminCollectionView(
              key: const ValueKey('coupons'),
              header: [
                tabs,
                const SizedBox(height: 12),
                puseBigButton(context, Icons.add_circle_outline,
                    (ar: 'إنشاء كوبون جديد', en: 'Create new coupon'), _createCoupon),
              ],
              searchHint: (ar: 'ابحث بكود الخصم', en: 'Search coupon code'),
              filters: const [
                (ar: 'الكل', en: 'All'),
                (ar: 'فعال', en: 'Active'),
                (ar: 'منتهي', en: 'Expired'),
              ],
              listTitle: (ar: 'الكوبونات', en: 'Coupons'),
              listIcon: Icons.confirmation_number_outlined,
              items: _coupons,
              actions: [
                AdminAction(label: (ar: 'إيقاف', en: 'Deactivate'), toast: (ar: 'تم إيقاف الكوبون (تجريبي)', en: 'Coupon deactivated (demo)'), color: AppColors.danger, outlined: true),
              ],
            )
          : AdminCollectionView(
              key: const ValueKey('banners'),
              header: [
                tabs,
                const SizedBox(height: 12),
                puseBigButton(
                  context,
                  Icons.add_photo_alternate_outlined,
                  (ar: 'رفع بانر جديد', en: 'Upload new banner'),
                  () => puseDemoToast(context, 'اختيار صورة البانر (تجريبي)', 'Pick banner image (demo)'),
                ),
              ],
              searchHint: (ar: 'ابحث في البانرات', en: 'Search banners'),
              filters: const [
                (ar: 'الكل', en: 'All'),
                (ar: 'ظاهر', en: 'Visible'),
                (ar: 'مخفي', en: 'Hidden'),
              ],
              listTitle: (ar: 'بانرات الصفحة الرئيسية', en: 'Home page banners'),
              listIcon: Icons.view_carousel_outlined,
              items: _banners,
              actions: [
                AdminAction(label: (ar: 'إخفاء/إظهار', en: 'Toggle visibility'), toast: (ar: 'تم التحديث (تجريبي)', en: 'Updated (demo)')),
                AdminAction(label: (ar: 'حذف', en: 'Delete'), toast: (ar: 'تم الحذف (تجريبي)', en: 'Deleted (demo)'), color: AppColors.danger, outlined: true),
              ],
            ),
    );
  }
}
