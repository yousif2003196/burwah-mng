import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_parts.dart';

class ServicesComplaintsServicesComplaintEscalationSheet extends StatelessWidget {
  final ServicesComplaintsServiceComplaint complaint;
  final AppLocalizations l10n;

  const ServicesComplaintsServicesComplaintEscalationSheet({super.key, 
    required this.complaint,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.textMuted,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: AppColors.surfaceLight,
                          child: MotionIcon(
                            Icons.forward_to_inbox_outlined,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.servicesComplaintEscalate,
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${l10n.servicesComplaintDetails} · ${complaint.id}',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.logoutCancel,
                          onPressed: () => Navigator.of(context).pop(false),
                          icon: const MotionIcon(Icons.close),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                  children: [
                    ScrollFx(child: ServicesComplaintsEscalationInfoCard(
                      title: complaint.service,
                      content: complaint.description,
                      icon: Icons.home_repair_service_outlined,
                    )),
                    const SizedBox(height: 10),
                    ScrollFx(child: ServicesComplaintsEscalationInfoCard(
                      title: l10n.servicesComplaintPartiesTitle,
                      content:
                          '${l10n.servicesComplaintClient}: ${complaint.client}\n${l10n.servicesComplaintProvider}: ${complaint.provider}',
                      icon: Icons.people_outline,
                    )),
                    const SizedBox(height: 10),
                    ScrollFx(child: ServicesComplaintsEscalationInfoCard(
                      title: l10n.servicesComplaintPriceLabel,
                      content:
                          '${complaint.price} ${l10n.servicesCurrency}\n${l10n.servicesRequestLocationLabel}: ${complaint.location}',
                      icon: Icons.payments_outlined,
                    )),
                    const SizedBox(height: 10),
                    ScrollFx(child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: AppColors.blueFill,
                        border: AppColors.blueEdge,
                        boxShadow: AppColors.blueGlow,
                        color: AppColors.primaryDark,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        l10n.servicesComplaintEscalationConfirmation,
                        textAlign: TextAlign.start,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 1.6,
                        ),
                      ),
                    )),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const MotionIcon(Icons.verified_user_outlined),
                      label: Text(l10n.productConfirmAction),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: Text(
                        l10n.logoutCancel,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ServicesComplaintsEscalationInfoCard extends StatelessWidget {
  final String title;
  final String content;
  final IconData icon;

  const ServicesComplaintsEscalationInfoCard({super.key, 
    required this.title,
    required this.content,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MotionIcon(icon, color: AppColors.infoDark, size: 19),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    content,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
