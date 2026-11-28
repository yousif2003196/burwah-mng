import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_parts.dart';

class MerchantProfileAuthorizationCard extends StatelessWidget {
  const MerchantProfileAuthorizationCard({super.key, 
    required this.l10n,
    required this.showDocumentDetails,
  });

  final AppLocalizations l10n;
  final Future<void> Function(AppLocalizations, String) showDocumentDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              merchantProfileDocumentIcon(Icons.assignment_ind_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l10n.merchantProfileAuthorizationCard,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.merchantProfileValidUntil,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        merchantProfilePill(
                          l10n.merchantProfileActive,
                          AppColors.surfaceLight,
                          AppColors.info,
                          icon: Icons.circle,
                        ),
                        merchantProfilePill(
                          'PDF',
                          AppColors.infoBorder,
                          AppColors.ink,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: l10n.merchantProfileOpenDocument,
                onPressed: () => showDocumentDetails(l10n, 'AUTH-SUP-4092'),
                icon: const MotionIcon(Icons.download_outlined, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showDocumentDetails(l10n, 'AUTH-SUP-4092'),
                  icon: const MotionIcon(Icons.visibility_outlined, size: 16),
                  label: Text(
                    l10n.merchantProfileOpenDocument,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
