import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_parts.dart';

class ServicesComplaintsServiceComplaintDetailsSheet extends StatelessWidget {
  final ServicesComplaintsServiceComplaint complaint;
  final AppLocalizations l10n;
  final bool isArabic;
  final ValueChanged<String> onCall;
  final ValueChanged<String> onChat;
  final VoidCallback onResolve;

  const ServicesComplaintsServiceComplaintDetailsSheet({super.key, 
    required this.complaint,
    required this.l10n,
    required this.isArabic,
    required this.onCall,
    required this.onChat,
    required this.onResolve,
  });

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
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
                  Text(
                    '${l10n.servicesComplaintDetails} · ${complaint.id}',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    complaint.service,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                children: [
                  ScrollFx(child: ServicesComplaintsComplaintDetailSection(
                    title: l10n.servicesComplaintPartiesTitle,
                    child: Column(
                      children: [
                        ServicesComplaintsComplaintPartyRow(
                          label: l10n.servicesComplaintClient,
                          name: complaint.client,
                          phone: complaint.clientPhone,
                          onCall: () => onCall(complaint.clientPhone),
                          onChat: () => onChat(complaint.client),
                          l10n: l10n,
                        ),
                        const Divider(height: 20),
                        ServicesComplaintsComplaintPartyRow(
                          label: l10n.servicesComplaintProvider,
                          name: complaint.provider,
                          phone: complaint.providerPhone,
                          onCall: () => onCall(complaint.providerPhone),
                          onChat: () => onChat(complaint.provider),
                          l10n: l10n,
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(height: 10),
                  ScrollFx(child: ServicesComplaintsComplaintDetailSection(
                    title: l10n.servicesComplaintProblemTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          complaint.description,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ServicesComplaintsComplaintDetailValue(
                          label: l10n.servicesComplaintFiledBy,
                          value: complaint.client,
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(height: 10),
                  ScrollFx(child: ServicesComplaintsComplaintDetailSection(
                    title: l10n.servicesComplaintServiceInfoTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ServicesComplaintsComplaintDetailValue(
                          label: l10n.servicesComplaintPriceLabel,
                          value: '${complaint.price} ${l10n.servicesCurrency}',
                        ),
                        const SizedBox(height: 9),
                        ServicesComplaintsComplaintDetailValue(
                          label: l10n.servicesRequestLocationLabel,
                          value: complaint.location,
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(height: 10),
                  ScrollFx(child: ServicesComplaintsComplaintDetailSection(
                    title: l10n.servicesComplaintPhotosTitle,
                    child: complaint.photoUrls.isEmpty
                        ? Text(
                            l10n.servicesComplaintNoPhotos,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          )
                        : SizedBox(
                            height: 120,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: complaint.photoUrls.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) => ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  complaint.photoUrls[index],
                                  width: 145,
                                  height: 120,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 145,
                                    height: 120,
                                    color: AppColors.surfaceLight,
                                    alignment: Alignment.center,
                                    child: MotionIcon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  )),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (complaint.status != ServicesComplaintsComplaintStatus.closed) ...[
                        SizedBox(
                          height: 46,
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onResolve,
                            icon: const MotionIcon(Icons.task_alt_outlined),
                            label: Text(l10n.servicesComplaintInvestigateAndResolve),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      SizedBox(
                        height: 46,
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const MotionIcon(Icons.close),
                          label: Text(l10n.logoutCancel),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ServicesComplaintsComplaintDetailSection extends StatelessWidget {
  final String title;
  final Widget child;

  const ServicesComplaintsComplaintDetailSection({super.key, 
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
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
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class ServicesComplaintsComplaintDetailValue extends StatelessWidget {
  final String label;
  final String value;

  const ServicesComplaintsComplaintDetailValue({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          CountText(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
}

class ServicesComplaintsComplaintPartyRow extends StatelessWidget {
  final String label;
  final String name;
  final String phone;
  final VoidCallback onCall;
  final VoidCallback onChat;
  final AppLocalizations l10n;

  const ServicesComplaintsComplaintPartyRow({super.key, 
    required this.label,
    required this.name,
    required this.phone,
    required this.onCall,
    required this.onChat,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.surfaceLight,
            child: MotionIcon(
              Icons.person_outline,
              size: 19,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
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
                const SizedBox(height: 3),
                Text(
                  name,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  phone,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.servicesCallPhone,
            onPressed: onCall,
            icon: const MotionIcon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: l10n.servicesProviderProfileChat,
            onPressed: onChat,
            icon: const MotionIcon(Icons.chat_outlined),
          ),
        ],
      );
}
