import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// "على بعد X كم" من نقطة الاستلام، أو "المسافة مش معروفة" لو المندوب ملوش موقع.
String courierDistanceText(BuildContext context, double? km) {
  if (km == null) return tr(context, 'المسافة مش معروفة', 'Distance unknown');
  final text = km < 10 ? km.toStringAsFixed(1) : km.toStringAsFixed(0);
  return tr(context, 'على بعد $text كم', '$text km away');
}

/// شارة «الأقرب» لأول مندوب في ترتيب السيرفر.
class NearestCourierBadge extends StatelessWidget {
  const NearestCourierBadge({super.key});

  @override
  Widget build(BuildContext context) =>
      OpsBadge(tr(context, 'الأقرب', 'Nearest'), tone: OpsTone.success, icon: Icons.near_me);
}

/// حالة الاتصال: نقطة خضرا/رمادي + متصل/غير متصل.
class CourierOnlineLabel extends StatelessWidget {
  const CourierOnlineLabel({super.key, required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? AppColors.success : AppColors.textSecondary;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(online ? tr(context, 'متصل', 'Online') : tr(context, 'غير متصل', 'Offline'),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    ]);
  }
}

/// صف مندوب في شيت الإسناد (من رد `assign/orders/{id}/couriers` كما هو). السيرفر بيرتب من الأقرب،
/// وأول واحد [nearest] بيتعلّم بشارة «الأقرب» وإطار أخضر.
class AssignCourierTile extends StatelessWidget {
  const AssignCourierTile({super.key, required this.courier, required this.onTap});

  final Map<String, dynamic> courier;

  /// null = مش متاح (معاه طلب / وصل حد العهدة).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = courier;
    final nearest = c.flag('nearest');
    final online = c.flag('isOnline', c.flag('online'));
    return OpsCard(
      onTap: onTap,
      borderColor: nearest ? AppColors.success : null,
      child: Row(children: [
        OpsAvatar(name: c.str('name'), image: c.strOrNull('image'), size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(
              courierDistanceText(context, c.dblOrNull('distanceKm')),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: nearest ? AppColors.success : AppColors.ink),
            ),
            const SizedBox(height: 2),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              CourierOnlineLabel(online: online),
              if (!c.flag('inZone', true))
                Text(tr(context, 'برا نطاقه', 'Out of zone'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (nearest) const NearestCourierBadge(),
          if (c.str('state') == 'busy') OpsBadge(tr(context, 'معاه طلب', 'Busy'), tone: OpsTone.warning),
          if (c.flag('atCashLimit')) OpsBadge(tr(context, 'وصل حد العهدة', 'Cash limit'), tone: OpsTone.danger),
        ]),
      ]),
    );
  }
}

/// شيت إسناد طلب لمندوب: المناديب من الأقرب للأبعد (`assign/orders/{id}/couriers`)، ولما يختار واحد
/// بيتسند له (`POST assign/orders/{id}`). المندوب اللي معاه طلب (أو وصل حد العهدة والطلب كاش) مش متاح.
/// بيرجّع true لو الإسناد اتم.
Future<bool> showAssignCourierSheet(BuildContext context, int orderId, {bool cash = false}) async {
  final api = sl<OpsApi>();
  final result = await OpsApi.guard(() async => asJsonList(await api.get('api/CouriersSupervisor/assign/orders/$orderId/couriers')));
  if (!context.mounted) return false;
  final couriers = result.fold((f) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
    return null;
  }, (list) => list);
  if (couriers == null) return false;
  final picked = await showOpsSheet<int>(
    context,
    (sheet) => OpsSheetBody(
      title: tr(sheet, 'اسند الطلب #$orderId', 'Assign order #$orderId'),
      subtitle: tr(sheet, 'المناديب من الأقرب للأبعد. المندوب عنده 7 دقايق يقبل.', 'Nearest first. The courier has 7 minutes.'),
      icon: Icons.two_wheeler,
      children: [
        if (couriers.isEmpty) OpsEmpty(text: tr(sheet, 'مفيش مناديب متاحين', 'No couriers available'), icon: Icons.two_wheeler),
        for (final c in couriers)
          AssignCourierTile(
            courier: c,
            onTap: c.str('state') == 'busy' || c.flag('atCashLimit') && cash ? null : () => Navigator.pop(sheet, c.integer('id')),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return false;
  return runAction(context, () async {
    final r = await OpsApi.guard(() => api.post('api/CouriersSupervisor/assign/orders/$orderId', {'courierId': picked}));
    return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
  });
}
