import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class ServiceProviderCard extends StatelessWidget {
  final ServiceProvider provider;
  final bool isArabic;
  final VoidCallback onTap;

  const ServiceProviderCard({super.key, 
    required this.provider,
    required this.isArabic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = isArabic ? provider.nameAr : provider.nameEn;
    final trade = isArabic ? provider.tradeAr : provider.tradeEn;
    final city = isArabic ? provider.cityAr : provider.cityEn;
    final feature = isArabic ? provider.featureAr : provider.featureEn;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.surfaceLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ServiceProviderIcon(icon: provider.icon),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ServiceProviderSmallBadge(
                label: provider.available
                    ? l10n.servicesProvidersAvailable
                    : l10n.servicesProvidersBusy,
                icon: Icons.circle,
                background: provider.available
                    ? AppColors.successLight
                    : AppColors.surfaceLight,
                foreground: provider.available
                    ? AppColors.successDark
                    : AppColors.textSecondary,
              ),
            ],
          ),
          if (provider.featured) ...[
            const SizedBox(height: 5),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: MotionIcon(
                Icons.verified,
                color: AppColors.infoDark,
                size: 17,
              ),
            ),
          ],
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 54),
            child: Text(
              trade,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.infoDark,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              if (provider.verified)
                ServiceProviderSmallBadge(
                  label: l10n.servicesProvidersCommercialRegister,
                  icon: Icons.assignment_turned_in_outlined,
                  background: AppColors.infoLight,
                  foreground: AppColors.ink,
                ),
              ServiceProviderSmallBadge(
                label: l10n.servicesProvidersLicense,
                icon: Icons.workspace_premium_outlined,
                background: AppColors.surfaceLight,
                foreground: AppColors.textSecondary,
              ),
              ServiceProviderSmallBadge(
                label: l10n.servicesProvidersServiceTerms,
                icon: Icons.speed_outlined,
                background: AppColors.successBorder,
                foreground: AppColors.successDark,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ServiceProviderFact(
                        icon: Icons.location_on_outlined,
                        text: city,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ServiceProviderFact(
                      icon: Icons.star_rounded,
                      text: provider.rating,
                      trailing: true,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      l10n.servicesProvidersTasksCount(provider.taskCount),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        feature,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.infoDark,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    if (provider.category == ServiceProviderCategory.moving)
                      ServiceProviderSmallBadge(
                        label: l10n.servicesProvidersExecutionWindow,
                        icon: Icons.access_time,
                        background: AppColors.surfaceHighlight,
                        foreground: AppColors.textSecondary,
                      )
                    else
                      ServiceProviderSmallBadge(
                        label: l10n.servicesProvidersCommitment(
                          provider.completionRate,
                        ),
                        icon: Icons.bolt_outlined,
                        background: AppColors.successBorder,
                        foreground: AppColors.successDark,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: ValueKey('provider_profile_${provider.id}'),
              onPressed: onTap,
              icon: const MotionIcon(Icons.assignment_turned_in_outlined, size: 18),
              label: Text(l10n.servicesProvidersViewProfile),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceProvidersSummaryCard extends StatelessWidget {
  final String value;
  final String label;
  final bool showDot;

  const ServiceProvidersSummaryCard({super.key, 
    required this.value,
    required this.label,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.surfaceLight),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (showDot) ...[
                MotionIcon(Icons.circle, color: AppColors.success, size: 8),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: CountText(
                  value,
                  maxLines: 1,
 softWrap: false,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                )),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceProviderCategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const ServiceProviderCategoryChip({super.key, 
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryDark : AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primaryDark : AppColors.cardBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class ServiceProviderIcon extends StatelessWidget {
  final IconData icon;

  const ServiceProviderIcon({super.key, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: MotionIcon(icon, color: AppColors.infoDark, size: 23),
    );
  }
}

class ServiceProviderSmallBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  const ServiceProviderSmallBadge({super.key, 
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(icon, color: foreground, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceProviderFact extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool trailing;

  const ServiceProviderFact({super.key, 
    required this.icon,
    required this.text,
    this.trailing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailing) ...[
          Text(
            text,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 3),
        ],
        MotionIcon(
          icon,
          color: trailing ? AppColors.warning : AppColors.textSecondary,
          size: 14,
        ),
        if (!trailing) ...[
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
