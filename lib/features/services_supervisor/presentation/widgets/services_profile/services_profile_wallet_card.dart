import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class ServicesProfileWalletCard extends StatelessWidget {
  const ServicesProfileWalletCard({super.key, 
    required this.l10n,
    required this.balance,
    required this.dues,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final double? balance;
  final double? dues;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.servicesProfileWalletTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              MotionIcon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.infoBorder,
                size: 25,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.servicesProfileWalletDescription,
              style: TextStyle(
                color: AppColors.info,
                fontSize: 10,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ServicesProfileWalletBalance(
                  label: l10n.servicesProfileAvailableBalance,
                  amount: servicesProfileMoney(balance),
                  currency: l10n.servicesProfileCurrency,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ServicesProfileWalletBalance(
                  label: l10n.servicesProfilePendingDues,
                  amount: servicesProfileMoney(dues),
                  currency: l10n.servicesProfileCurrency,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => Navigator.of(hostContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ServicesSupervisorWalletScreen(
                    owner: SupervisorWalletOwner.services,
                  ),
                ),
              ),
              icon: const MotionIcon(Icons.arrow_back, size: 18),
              label: Text(l10n.servicesProfileOpenWallet),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: AppColors.infoBorder,
                alignment: AlignmentDirectional.center,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String servicesProfileMoney(double? v) {
  if (v == null) return '—';
  return v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

class ServicesProfileWalletBalance extends StatelessWidget {
  final String label;
  final String amount;
  final String currency;

  const ServicesProfileWalletBalance({super.key, 
    required this.label,
    required this.amount,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        boxShadow: AppColors.blueGlow,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.cardBorder,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 5),
          CountText(
            amount,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            currency,
            style: TextStyle(
              color: AppColors.info,
              fontSize: 8,
            ),
          ),
        ],
      ),
    );
  }
}
