import 'package:flutter/material.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Cash limits, read only: the general limit for the supervisor's couriers,
/// the alert percent, whether cash orders stop at the limit, and couriers
/// with a limit of their own. The finance supervisor sets all of them.
class CashLimitsScreen extends StatefulWidget {
  const CashLimitsScreen({super.key});

  @override
  State<CashLimitsScreen> createState() => _CashLimitsScreenState();
}

class _CashLimitsScreenState extends State<CashLimitsScreen> {
  late final _cubit = RemoteCubit<CashLimits>(csRepo.cashLimits)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حدود العهدة', 'Cash limits'),
      subtitle: tr(context, 'أقصى مبلغ كاش يفضل مع المندوب', 'Max cash a courier may hold'),
      body: OpsRemoteList<CashLimits>(
        cubit: _cubit,
        builder: (context, l) => [
          OpsNote(tr(context, 'حدود العهدة بيحددها المدير المالي. لو محتاج تغيير كلّمه.',
              'Cash limits are set by the finance supervisor; contact him for a change.')),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'الحد العام لكل المناديب', 'General limit for all couriers')),
              Text(money(l.generalLimit), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 10),
              OpsInfo(tr(context, 'تنبيه للمندوب لما يوصل لـ', 'Alert the courier at'), '${l.alertPercent}%'),
              const SizedBox(height: 6),
              OpsInfo(
                tr(context, 'لما يوصل للحد', 'At the limit'),
                l.stopCashAtLimit
                    ? tr(context, 'يقف استلام طلبات الكاش لحد ما يسلّم العهدة', 'Cash orders stop until the cash is handed over')
                    : tr(context, 'يكمل عادي (تنبيه بس)', 'Keeps working (alert only)'),
              ),
            ]),
          ),
          OpsSectionTitle(
            tr(context, 'حدود خاصة', 'Custom limits'),
            trailing: Text(tr(context, 'بتغطّي على الحد العام', 'Override the general limit'),
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
          if (l.overrides.isEmpty)
            OpsEmpty(text: tr(context, 'مفيش مندوب عنده حد خاص', 'No courier has a custom limit'), icon: Icons.speed_outlined)
          else
            OpsCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final c in l.overrides)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: OpsAvatar(name: c.name, image: c.image, size: 40),
                    title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(tr(context, 'معاه ${money(c.cashInHand)}', 'Holding ${money(c.cashInHand)}')),
                    trailing: Text(money(c.limit ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}
