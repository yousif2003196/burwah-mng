import 'package:flutter/material.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

class SupervisorAccountMetrics extends StatelessWidget {
  const SupervisorAccountMetrics({super.key, 
    required this.me,
    required this.n,
    required this.hostContext,
  });

  final Map<String, dynamic>? me;
  final String Function(String) n;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final avg = me?['myAverageReviewMinutes'];
    final avgText = avg is num ? (avg < 10 ? avg.toStringAsFixed(1) : avg.round().toString()) : '—';
    final tiles = <(IconData, String, String, String, Color)>[
      (Icons.task_alt, 'قراراتي الشهر ده', n('decisionsThisMonth'), 'على التجار ومنتجاتهم', AppColors.info),
      (Icons.verified_outlined, 'تجار قبلتهم', n('approvedThisMonth'), '${n('rejectedThisMonth')} رفض/طلب بيانات', AppColors.success),
      (Icons.timer_outlined, 'متوسط وقت المراجعة', avgText, 'دقيقة من الفتح للقرار (${n('myMeasuredDecisions')} قرار)', AppColors.info),
      (Icons.block, 'إيقاف وإخفاء', '${n('suspendedThisMonth')} / ${n('productsHiddenThisMonth')}', 'تجار موقوفين / منتجات اتخفت', AppColors.warning),
    ];
    return LayoutBuilder(
      builder: (hostContext, c) {
        const gap = 9.0;
        final w = (c.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles)
              Container(
                width: w,
                height: 98,
                padding: const EdgeInsets.all(10),
                decoration: supervisorAccountCard,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(t.$1, size: 16, color: t.$5),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(t.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 10)),
                      ),
                    ]),
                    const Spacer(),
                    Text(t.$3, style: TextStyle(color: AppColors.ink, fontSize: 20, fontWeight: FontWeight.w800)),
                    Text(t.$4,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.$5, fontSize: 9)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

ApiConsumer get supervisorAccountApi => sl<ApiConsumer>(instanceName: 'berwah');

String supervisorAccountMoney(double? v) =>
    v == null ? '—' : (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

BoxDecoration get supervisorAccountCard => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.cardBorder),
    );

Widget supervisorAccountRow(IconData icon, String title, String subtitle, VoidCallback onTap, {Widget? trailing}) => Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: AppColors.ink, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 10)),
                  ],
                ),
              ),
              trailing ?? Icon(Icons.chevron_left, color: AppColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
