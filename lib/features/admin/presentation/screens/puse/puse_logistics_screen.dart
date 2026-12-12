import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/live_map_screen.dart';

/// PUSE — التوصيل (المرحلة 6):
/// التتبع الحي = خريطة مشرف المناديب نفسها (الأدمن من غير نطاق فبيشوف كل المحافظات).
/// النطاقات والأسعار = `api/BossOfSupervisor/radius-settings` (نطاق المتاجر والكباتن) و
/// `api/FinanceRates/delivery-pricing` (السعر الأساسي، الرينج، سعر الكيلو) بنفس منطق المدير التنفيذي والمالي.
class PuseLogisticsScreen extends StatefulWidget {
  const PuseLogisticsScreen({super.key});

  @override
  State<PuseLogisticsScreen> createState() => _PuseLogisticsScreenState();
}

class _PuseLogisticsScreenState extends State<PuseLogisticsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'التوصيل', en: 'Delivery')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: AdminSegmentedTabs(
            labels: [
              adminText(context, ar: 'التتبع الحي', en: 'Live tracking'),
              adminText(context, ar: 'النطاقات والأسعار', en: 'Zones & pricing'),
            ],
            icons: const [Icons.map_outlined, Icons.tune_rounded],
            selected: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ),
        Expanded(child: _tab == 0 ? const LiveMapScreen() : const _PricingTab()),
      ]),
    );
  }
}

class _PricingTab extends StatefulWidget {
  const _PricingTab();

  @override
  State<_PricingTab> createState() => _PricingTabState();
}

class _PricingTabState extends State<_PricingTab> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<PlatformJson>(_api.radiusSettings)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  String _km(num v) => adminText(context, ar: '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} كم', en: '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} km');

  Future<void> _editRadius(PlatformJson s) async {
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'النطاقات', en: 'Zones'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      note: adminText(context,
          ar: 'بتتطبق فورًا على كل التجار والكباتن ويوصلهم إشعار.', en: 'Applies immediately to all stores and captains, who get notified.'),
      fields: [
        puseField(adminText(context, ar: 'نطاق خدمة المتجر (كم)', en: 'Store service radius (km)'),
            initial: s.str('storeServiceRadiusKm'), number: true),
        puseField(adminText(context, ar: 'أقصى مشوار للكابتن (كم)', en: 'Max captain trip (km)'),
            initial: s.str('courierMaxTripKm'), number: true),
        puseField(adminText(context, ar: 'أقصى مشوار بالعجلة (كم)', en: 'Max bicycle trip (km)'),
            initial: s.str('bicycleMaxTripKm'), number: true),
      ],
    );
    if (values == null || !mounted) return;
    final result = await _api.saveRadius(
      storeKm: double.tryParse(values[0]),
      courierKm: double.tryParse(values[1]),
      bicycleKm: double.tryParse(values[2]),
    );
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  Future<void> _editPricing(PlatformJson s) async {
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'سعر التوصيل', en: 'Delivery price'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      note: adminText(context,
          ar: 'نفس إعداد المشرف المالي، وبيتسجل باسمك.', en: 'Same setting the finance supervisor uses; logged under your name.'),
      fields: [
        puseField(adminText(context, ar: 'السعر الأساسي (ج.م)', en: 'Base fee (EGP)'), initial: s.str('baseDeliveryFee'), number: true),
        puseField(adminText(context, ar: 'الرينج اللي بيغطيه (كم)', en: 'Distance it covers (km)'),
            initial: s.str('deliveryFreeDistanceKm'), number: true),
        puseField(adminText(context, ar: 'سعر الكيلو الزيادة (ج.م)', en: 'Per extra km (EGP)'),
            initial: s.str('deliveryPricePerExtraKm'), number: true),
      ],
    );
    if (values == null || !mounted) return;
    final result = await _api.saveDeliveryPricing(
      baseFee: num.tryParse(values[0]),
      freeKm: double.tryParse(values[1]),
      perExtraKm: num.tryParse(values[2]),
    );
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<PlatformJson>(
      cubit: _cubit,
      builder: (context, s) {
        final d = s.obj('defaults');
        final history = s.objs('history');
        return [
          AdminSectionTitle(icon: Icons.radar_outlined, title: adminText(context, ar: 'النطاقات', en: 'Zones')),
          AdminCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PuseInfoLine(adminText(context, ar: 'نطاق خدمة المتجر', en: 'Store radius'),
                  '${_km(s.dbl('storeServiceRadiusKm'))}  (${adminText(context, ar: 'الأصلي', en: 'default')} ${_km(d.dbl('storeServiceRadiusKm'))})'),
              PuseInfoLine(adminText(context, ar: 'أقصى مشوار للكابتن', en: 'Max captain trip'),
                  '${_km(s.dbl('courierMaxTripKm'))}  (${adminText(context, ar: 'الأصلي', en: 'default')} ${_km(d.dbl('courierMaxTripKm'))})'),
              PuseInfoLine(adminText(context, ar: 'أقصى مشوار بالعجلة', en: 'Max bicycle trip'),
                  '${_km(s.dbl('bicycleMaxTripKm'))}  (${adminText(context, ar: 'الأصلي', en: 'default')} ${_km(d.dbl('bicycleMaxTripKm'))})'),
              const SizedBox(height: 8),
              AdminPrimaryButton(label: adminText(context, ar: 'تعديل النطاقات', en: 'Edit zones'), onPressed: () => _editRadius(s)),
            ]),
          ),
          const SizedBox(height: 14),
          AdminSectionTitle(icon: Icons.payments_outlined, title: adminText(context, ar: 'سعر التوصيل', en: 'Delivery price')),
          AdminCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PuseInfoLine(adminText(context, ar: 'السعر الأساسي', en: 'Base fee'), puseMoney(context, s.dbl('baseDeliveryFee'))),
              PuseInfoLine(adminText(context, ar: 'بيغطي لحد', en: 'Covers up to'), _km(s.dbl('deliveryFreeDistanceKm'))),
              PuseInfoLine(adminText(context, ar: 'كل كيلو زيادة', en: 'Each extra km'), puseMoney(context, s.dbl('deliveryPricePerExtraKm'))),
              const SizedBox(height: 8),
              AdminPrimaryButton(
                  label: adminText(context, ar: 'تعديل السعر', en: 'Edit price'), onPressed: () => _editPricing(s), outlined: true),
            ]),
          ),
          const SizedBox(height: 10),
          AdminInfoBox(
            icon: Icons.info_outline,
            title: adminText(context, ar: 'حدود الكاش مع المناديب', en: 'Courier cash limits'),
            body: adminText(context,
                ar: 'أقصى كاش مع المندوب من «التجار والمحافظ ← إعدادات المحافظ».',
                en: 'Max courier cash is under Merchants & wallets → Wallet settings.'),
          ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 14),
            AdminSectionTitle(icon: Icons.history_rounded, title: adminText(context, ar: 'آخر التعديلات', en: 'Recent changes')),
            for (final h in history) ...[
              AdminListRow(
                icon: Icons.edit_note_rounded,
                color: AppColors.textSecondary,
                title: h.str('change'),
                subtitle: '${h.str('by')} • ${puseDate(h.date('at'))}',
              ),
              const SizedBox(height: 6),
            ],
          ],
        ];
      },
    );
  }
}
