import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class HeadOverviewSectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const HeadOverviewSectionTitle({super.key, required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Text(title,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
        ),
        if (action != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(action!,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.info)),
            ),
          ),
      ]);
}

/// Welcome card: the key number (pending requests) in large type with three
/// indicators below.
class HeadOverviewHeroCard extends StatelessWidget {
  final int pending;
  final int todayActions;
  final int activeSupervisors;
  final int openComplaints;

  const HeadOverviewHeroCard({super.key, 
    required this.pending,
    required this.todayActions,
    required this.activeSupervisors,
    required this.openComplaints,
  });

  @override
  Widget build(BuildContext context) {
    final soft = Colors.white.withValues(alpha: 0.78);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        boxShadow: AppColors.blueGlow,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      headSupervisorText(context,
                          arabic: 'مرحباً المدير التنفيذي',
                          english: 'Welcome, Head Supervisor'),
                      style: TextStyle(fontSize: 12, color: soft)),
                  const SizedBox(height: 4),
                  pending == 0
                      ? Text(
                          headSupervisorText(context,
                              arabic: 'لا طلبات بانتظار قرارك',
                              english: 'No requests awaiting you'),
                          style: const TextStyle(
                              fontSize: 20,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: Colors.white))
                      : Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 6,
                          children: [
                            CountText('$pending',
                                style: const TextStyle(
                                    fontSize: 30,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                  headSupervisorText(context,
                                      arabic: 'طلبات بانتظار قرارك',
                                      english: 'requests awaiting you'),
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: soft)),
                            ),
                          ],
                        ),
                ],
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const MotionIcon(Icons.shield_outlined,
                  color: Colors.white, size: 26),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            _HeroStat(
                value: '$todayActions',
                label: headSupervisorText(context,
                    arabic: 'إجراءات اليوم', english: 'Actions today')),
            const SizedBox(width: 8),
            _HeroStat(
                value: '$activeSupervisors',
                label: headSupervisorText(context,
                    arabic: 'مدير حركة متصل', english: 'Managers online')),
            const SizedBox(width: 8),
            _HeroStat(
                value: '$openComplaints',
                label: headSupervisorText(context,
                    arabic: 'شكاوى مفتوحة', english: 'Open complaints')),
          ]),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;

  const _HeroStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CountText(value,
                  style: const TextStyle(
                      fontSize: 20,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.78))),
            ],
          ),
        ),
      );
}

class HeadOverviewMetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final Color background;
  final VoidCallback? onTap;

  const HeadOverviewMetricCard({super.key, 
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    required this.background,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: MotionIcon(icon, color: color, size: 19),
                ),
                const SizedBox(height: 10),
                CountText(value,
                    style: TextStyle(
                        fontSize: 26,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 2),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      );
}
