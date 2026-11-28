import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_collection_view.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

class PuseLogisticsScreen extends StatefulWidget {
  const PuseLogisticsScreen({super.key});

  @override
  State<PuseLogisticsScreen> createState() => _PuseLogisticsScreenState();
}

class _PuseLogisticsScreenState extends State<PuseLogisticsScreen> {
  int _tab = 0;

  static const _couriers = <AdminItem>[
    AdminItem(
      title: (ar: 'سعد المطيري', en: 'Saad Al-Mutairi'),
      subtitle: (ar: 'في الطريق للتسليم • طلب #ORD-77120', en: 'Delivering • order #ORD-77120'),
      icon: Icons.two_wheeler_outlined,
      tone: AdminTone.info,
      status: (ar: 'يوصّل', en: 'Delivering'),
      group: 1,
      details: [((ar: 'المنطقة', en: 'Zone'), (ar: 'شمال الرياض', en: 'North Riyadh'))],
    ),
    AdminItem(
      title: (ar: 'ياسر الحازمي', en: 'Yasser Al-Hazmi'),
      subtitle: (ar: 'متاح بانتظار طلب', en: 'Available, awaiting an order'),
      icon: Icons.two_wheeler_outlined,
      tone: AdminTone.success,
      status: (ar: 'متاح', en: 'Available'),
      group: 2,
    ),
  ];

  static const _zones = <AdminItem>[
    AdminItem(
      title: (ar: 'شمال الرياض', en: 'North Riyadh'),
      subtitle: (ar: 'عمولة التوصيل 12 ج.م • عمولة التطبيق 8%', en: 'Delivery fee EGP 12 • app commission 8%'),
      icon: Icons.polyline_outlined,
      tone: AdminTone.success,
      status: (ar: 'مفعلة', en: 'Active'),
      group: 1,
      details: [
        ((ar: 'نطاق التغطية', en: 'Coverage'), (ar: '12 كم من المركز', en: '12 km from center')),
      ],
    ),
    AdminItem(
      title: (ar: 'جدة - وسط', en: 'Jeddah - Center'),
      subtitle: (ar: 'عمولة التوصيل 15 ج.م • عمولة التطبيق 10%', en: 'Delivery fee EGP 15 • app commission 10%'),
      icon: Icons.polyline_outlined,
      tone: AdminTone.success,
      status: (ar: 'مفعلة', en: 'Active'),
      group: 1,
    ),
    AdminItem(
      title: (ar: 'الدمام - الكورنيش', en: 'Dammam - Corniche'),
      subtitle: (ar: 'قيد الإعداد', en: 'Being configured'),
      icon: Icons.polyline_outlined,
      tone: AdminTone.warning,
      status: (ar: 'مسودة', en: 'Draft'),
      group: 2,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = AdminSegmentedTabs(
      labels: [
        adminText(context, ar: 'التتبع الحي', en: 'Live tracking'),
        adminText(context, ar: 'مناطق الخدمة', en: 'Service zones'),
      ],
      icons: const [Icons.my_location_outlined, Icons.polyline_outlined],
      selected: _tab,
      onChanged: (i) => setState(() => _tab = i),
    );
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'التوصيل والتغطية', en: 'Logistics & coverage')),
      body: _tab == 0
          ? AdminCollectionView(
              key: const ValueKey('live'),
              header: [
                tabs,
                const SizedBox(height: 12),
                const _MapPlaceholder(),
              ],
              searchHint: (ar: 'ابحث عن مندوب', en: 'Search a courier'),
              filters: const [
                (ar: 'الكل', en: 'All'),
                (ar: 'يوصّل', en: 'Delivering'),
                (ar: 'متاح', en: 'Available'),
              ],
              listTitle: (ar: 'المناديب على الخريطة', en: 'Couriers on map'),
              listIcon: Icons.two_wheeler_outlined,
              items: _couriers,
              actions: const [
                AdminAction(
                  label: (ar: 'محادثة المندوب', en: 'Chat courier'),
                  toast: (ar: 'فتح المحادثة (تجريبي)', en: 'Opening chat (demo)'),
                ),
              ],
            )
          : AdminCollectionView(
              key: const ValueKey('zones'),
              header: [
                tabs,
                const SizedBox(height: 12),
                puseBigButton(
                  context,
                  Icons.add_location_alt_outlined,
                  (ar: 'إضافة منطقة خدمة', en: 'Add service zone'),
                  () => puseDemoToast(context, 'رسم النطاق على الخريطة (تجريبي)', 'Draw zone on map (demo)'),
                ),
              ],
              searchHint: (ar: 'ابحث عن منطقة', en: 'Search a zone'),
              filters: const [
                (ar: 'الكل', en: 'All'),
                (ar: 'مفعلة', en: 'Active'),
                (ar: 'مسودة', en: 'Draft'),
              ],
              listTitle: (ar: 'النطاقات الجغرافية', en: 'Geofencing zones'),
              listIcon: Icons.map_outlined,
              items: _zones,
              actions: const [
                AdminAction(
                  label: (ar: 'تعديل النطاق والعمولات', en: 'Edit zone & fees'),
                  toast: (ar: 'فتح التعديل (تجريبي)', en: 'Opening editor (demo)'),
                ),
              ],
            ),
    );
  }
}

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.infoBorder),
      ),
      child: Stack(
        children: [
          Center(
            child: MotionIcon(Icons.map_outlined, size: 70, color: AppColors.infoBorder),
          ),
          Align(
            alignment: Alignment(-0.5, -0.3),
            child: MotionIcon(Icons.location_on, color: AppColors.info),
          ),
          Align(
            alignment: Alignment(0.4, 0.2),
            child: MotionIcon(Icons.location_on, color: AppColors.success),
          ),
          Align(
            alignment: Alignment(0.7, -0.5),
            child: MotionIcon(Icons.location_on, color: AppColors.warning),
          ),
          PositionedDirectional(
            bottom: 8,
            start: 10,
            child: Text(
              adminText(context,
                  ar: 'خريطة حية (تُربط لاحقاً بـ Maps API)',
                  en: 'Live map (to be linked to Maps API)'),
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
