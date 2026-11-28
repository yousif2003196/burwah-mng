import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_escalation_store.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_parts.dart';

class ServicesComplaintsComplaintCard extends StatelessWidget {
  final ServicesComplaintsServiceComplaint complaint;
  final VoidCallback onOpen;
  final VoidCallback onAction;
  final VoidCallback onEscalate;
  final ServicesEscalation? escalation;
  final bool overdue;

  const ServicesComplaintsComplaintCard({super.key, 
    required this.complaint,
    required this.onOpen,
    required this.onAction,
    required this.onEscalate,
    this.escalation,
    this.overdue = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isClosed = complaint.status == ServicesComplaintsComplaintStatus.closed;
    final isWaiting = complaint.status == ServicesComplaintsComplaintStatus.waiting;
    final statusLabel = isClosed
        ? l10n.servicesComplaintClosed
        : isWaiting
            ? l10n.servicesComplaintWaitingProvider
            : l10n.servicesComplaintUnderReview;
    final statusColor = isClosed
        ? AppColors.success
        : isWaiting
            ? AppColors.info
            : AppColors.primaryDark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: servicesComplaintsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isClosed
                      ? AppColors.successBorder
                      : AppColors.dangerBorder,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: MotionIcon(
                  isClosed
                      ? Icons.check_circle
                      : isWaiting
                          ? Icons.cloud_upload_outlined
                          : Icons.priority_high,
                  color: isClosed ? AppColors.success : AppColors.danger,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '#${complaint.id}',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (overdue) ...[
                ServicesComplaintsBadge(
                  label: l10n.localeName.startsWith('ar') ? 'متأخرة' : 'Overdue',
                  color: AppColors.danger,
                ),
                const SizedBox(width: 5),
              ],
              ServicesComplaintsBadge(
                label: escalation != null
                    ? escalation!.status.labelAr
                    : complaint.escalated
                        ? l10n.servicesComplaintEscalated
                        : complaint.priority,
                color: complaint.escalated || escalation != null
                    ? AppColors.danger
                    : AppColors.primaryDark,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Flexible(child: ServicesComplaintsBadge(label: statusLabel, color: statusColor)),
              const SizedBox(width: 7),
              MotionIcon(Icons.access_time,
                  size: 14, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  complaint.age,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          ServicesComplaintsPartiesPanel(complaint: complaint, l10n: l10n),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Text(
                  complaint.service,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              MotionIcon(Icons.home_repair_service_outlined,
                  color: AppColors.info, size: 19),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            complaint.description,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 10),
          if (isClosed) ...[
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                l10n.servicesComplaintResolutionRecorded,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onOpen,
              icon: const MotionIcon(Icons.lock_outline, size: 15),
              label: Text(l10n.servicesComplaintClosedAudit),
            ),
          ] else ...[
            SizedBox(
              height: 44,
              child: FilledButton.icon(
                onPressed: onOpen,
                icon: const MotionIcon(Icons.manage_search, size: 18),
                label: Text(
                  l10n.servicesComplaintInvestigateAndResolve,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ServicesComplaintsActionButton(
                    icon: isWaiting
                        ? Icons.swap_horiz
                        : Icons.contact_support_outlined,
                    label: complaint.action,
                    onPressed: onAction,
                  ),
                ),
                if (!isWaiting &&
                    (escalation == null || escalation!.canEscalateAgain)) ...[
                  const SizedBox(width: 7),
                  Expanded(
                    child: ServicesComplaintsActionButton(
                      icon: Icons.north_east,
                      label: l10n.servicesComplaintEscalate,
                      onPressed: onEscalate,
                      danger: true,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class ServicesComplaintsPartiesPanel extends StatelessWidget {
  final ServicesComplaintsServiceComplaint complaint;
  final AppLocalizations l10n;

  const ServicesComplaintsPartiesPanel({super.key, required this.complaint, required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: ServicesComplaintsPartyInfo(
              icon: Icons.person_outline,
              label: l10n.servicesComplaintClient,
              name: complaint.client,
              detail: l10n.servicesComplaintRiyadh,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: ServicesComplaintsPartyInfo(
              icon: Icons.storefront_outlined,
              label: l10n.servicesComplaintProvider,
              name: complaint.provider,
              detail: l10n.servicesComplaintProviderId(complaint.id),
            ),
          ),
        ],
      ),
    );
  }
}

class ServicesComplaintsPartyInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String name;
  final String detail;

  const ServicesComplaintsPartyInfo({super.key, 
    required this.icon,
    required this.label,
    required this.name,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(icon, color: AppColors.info, size: 15),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 8)),
              const SizedBox(height: 3),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 7),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ServicesComplaintsBadge extends StatelessWidget {
  final String label;
  final Color color;

  const ServicesComplaintsBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 145),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class ServicesComplaintsActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool danger;

  const ServicesComplaintsActionButton({super.key, 
    required this.icon,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = danger ? AppColors.danger : AppColors.primaryDark;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: AppColors.surfaceLight,
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        textStyle: const TextStyle(fontSize: 9),
      ),
      child: Row(
        children: [
          MotionIcon(icon, size: 15),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
