import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_complaint.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class WasalnyEscalationSummaryCard extends StatelessWidget {
  final WasalnyComplaint complaint;
  final AppLocalizations l10n;

  const WasalnyEscalationSummaryCard({super.key, 
    required this.complaint,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.wasalnyComplaintEscalationFileLabel,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.warningBorder,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MotionIcon(
                        Icons.circle,
                        size: 7,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        l10n.wasalnyComplaintEscalationPending,
                        style: TextStyle(
                          color: AppColors.warningDark,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: _EscalationValueCell(
                    label: l10n.wasalnyComplaintDealCode,
                    value: complaint.dealCode ?? complaint.id,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _EscalationValueCell(
                    label: l10n.wasalnyComplaintEscalationHeldAmount,
                    value: complaint.heldAmount ??
                        l10n.wasalnyComplaintEscalationNoHeldAmount,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _EscalationValueCell extends StatelessWidget {
  final String label;
  final String value;

  const _EscalationValueCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
            const SizedBox(height: 4),
            CountText(
              value,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class WasalnyEscalationSectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const WasalnyEscalationSectionTitle({super.key, 
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ],
      );
}

class WasalnyEscalationPartyCard extends StatelessWidget {
  final String label;
  final String name;
  final IconData icon;

  const WasalnyEscalationPartyCard({super.key, 
    required this.label,
    required this.name,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceHighlight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MotionIcon(icon, size: 13, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              name,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class WasalnyEscalationEvidenceCard extends StatelessWidget {
  final String title;
  final String description;
  final AppLocalizations l10n;
  final bool verified;

  const WasalnyEscalationEvidenceCard({super.key, 
    required this.title,
    required this.description,
    required this.l10n,
    this.verified = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: verified ? AppColors.infoBorder : AppColors.surfaceHighlight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (verified)
                  MotionIcon(
                    Icons.verified_outlined,
                    color: AppColors.info,
                    size: 18,
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              description,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.6,
              ),
            ),
          ],
        ),
      );
}
