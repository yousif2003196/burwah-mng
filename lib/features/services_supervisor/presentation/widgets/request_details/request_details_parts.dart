import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

enum RequestDetailsServiceCategory { maintenance, electrical, moving }

class RequestDetailsCostCard extends StatelessWidget {
  const RequestDetailsCostCard({super.key, 
    required this.l10n,
    required this.price,
    required this.diagnosticFee,
    required this.workFee,
  });

  final AppLocalizations l10n;
  final String price;
  final String diagnosticFee;
  final String workFee;

  @override
  Widget build(BuildContext context) {
    return RequestDetailsDetailCard(
      child: Column(
        children: [
          RequestDetailsSectionTitle(
            icon: Icons.payments_outlined,
            title: l10n.servicesEstimatedCost,
            trailing: RequestDetailsPill(
              label: l10n.servicesApprovedEstimate,
              background: AppColors.infoBorder,
              foreground: AppColors.infoDark,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.servicesEstimatedCostTotal,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
                MotionIcon(
                  Icons.request_quote_outlined,
                  color: AppColors.infoDark,
                  size: 18,
                ),
                const SizedBox(width: 7),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CountText(
                      price,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      l10n.servicesCurrency,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: RequestDetailsCostBreakdown(
                  label: l10n.servicesInspectionFee,
                  amount: diagnosticFee,
                  currency: l10n.servicesCurrency,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: RequestDetailsCostBreakdown(
                  label: l10n.servicesLaborAndPartsFee,
                  amount: workFee,
                  currency: l10n.servicesCurrency,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

InputDecoration requestDetailsFieldDecoration() {
  return InputDecoration(
    filled: true,
    fillColor: AppColors.surfaceLight,
    prefixIcon: MotionIcon(
      Icons.assignment_outlined,
      color: AppColors.infoDark,
      size: 20,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(12),
    ),
  );
}

class RequestDetailsDetailCard extends StatelessWidget {
  final Widget child;

  const RequestDetailsDetailCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: child,
    );
  }
}

class RequestDetailsSectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const RequestDetailsSectionTitle({super.key, 
    required this.icon,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        MotionIcon(icon, color: AppColors.infoDark, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class RequestDetailsPill extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const RequestDetailsPill({super.key, 
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class RequestDetailsCostBreakdown extends StatelessWidget {
  final String label;
  final String amount;
  final String currency;

  const RequestDetailsCostBreakdown({super.key, 
    required this.label,
    required this.amount,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: $amount $currency',
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 9,
      ),
    );
  }
}

class RequestDetailsPeriodButton extends StatelessWidget {
  final bool selected;
  final String label;
  final VoidCallback onTap;

  const RequestDetailsPeriodButton({super.key, 
    required this.selected,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: MotionIcon(
          selected ? Icons.nightlight_outlined : Icons.wb_sunny_outlined,
          size: 17,
        ),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10),
        ),
        style: FilledButton.styleFrom(
          backgroundColor:
              selected ? AppColors.primaryDark : AppColors.surfaceLight,
          foregroundColor: selected ? Colors.white : AppColors.textSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 7),
        ),
      ),
    );
  }
}
