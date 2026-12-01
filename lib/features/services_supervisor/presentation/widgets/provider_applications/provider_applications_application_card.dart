import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_misc.dart';

class ProviderApplicationsApplicationCard extends StatelessWidget {
  const ProviderApplicationsApplicationCard({super.key, 
    required this.item,
    required this.busy,
    required this.onOpen,
    required this.onDecide,
    required this.onReopen,
  });

  final ProviderApplicationItem item;
  final bool busy;
  final VoidCallback onOpen;
  final ValueChanged<String> onDecide;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (item.phone != null) item.phone!,
      if (item.place.isNotEmpty) item.place,
      providerApplicationsAgo(item.submittedAt),
    ].join(' • ');
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ProviderApplicationsAvatar(url: item.selfieUrl, name: item.name),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                      ],
                    ),
                  ),
                  if (item.isPending && item.attempts > 1)
                    Container(
                      margin: const EdgeInsetsDirectional.only(start: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(99)),
                      child: Text('إعادة تقديم (${item.attempts})',
                          style: TextStyle(color: AppColors.warningDark, fontSize: 10, fontWeight: FontWeight.bold)),
                    )
                  else if (!item.isPending)
                    ProviderApplicationsStatusPill(item.status),
                ],
              ),
              if (item.isPending) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ProviderApplicationsDocThumb(label: 'البطاقة وش', url: item.idFrontUrl, icon: Icons.badge_outlined)),
                    const SizedBox(width: 6),
                    Expanded(child: ProviderApplicationsDocThumb(label: 'البطاقة ضهر', url: item.idBackUrl, icon: Icons.credit_card)),
                    const SizedBox(width: 6),
                    Expanded(child: ProviderApplicationsDocThumb(label: 'سيلفي', url: item.selfieUrl, icon: Icons.photo_camera_front_outlined)),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              ProviderApplicationsServiceChips(item.services),
              if (!item.isPending) ...[
                const SizedBox(height: 8),
                if (item.reason != null)
                  Text('السبب: ${item.reason}',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(
                  'القرار: ${providerApplicationsStamp(item.decidedAt)}${item.decidedBy == null ? '' : ' • ${item.decidedBy}'}',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                ),
              ],
              const SizedBox(height: 10),
              item.isPending
                  ? ProviderApplicationsDecisionButtons(busy: busy, onDecide: onDecide)
                  : ProviderApplicationsReopenButton(busy: busy, onTap: onReopen),
            ],
          ),
        ),
      ),
    );
  }
}
