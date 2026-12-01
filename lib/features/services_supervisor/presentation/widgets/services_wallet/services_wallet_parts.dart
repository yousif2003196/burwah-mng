import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/finance/domain/entities/withdrawal_request_entity.dart';
import 'package:barwah_app/features/finance/presentation/widgets/withdrawal_request_details_sheet.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_transaction_tile.dart';

enum ServicesWalletWalletPayoutMethod { instapay, mobileWallet, bank }

enum SupervisorWalletOwner { merchant, product, services, wasalny }

class ServicesWalletHistory extends StatelessWidget {
  const ServicesWalletHistory({super.key, 
    required this.l10n,
    required this.isLoadingRequests,
    required this.loadRequests,
    required this.requestsLoadFailed,
    required this.requests,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final bool isLoadingRequests;
  final Future<void> Function() loadRequests;
  final bool requestsLoadFailed;
  final List<WithdrawalRequestEntity> requests;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.servicesWalletHistoryTitle,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: isLoadingRequests ? null : loadRequests,
              icon: const MotionIcon(Icons.refresh, size: 16),
              label: Text(l10n.refreshBalances),
            ),
          ],
        ),
        if (isLoadingRequests)
          const Center(child: CircularProgressIndicator())
        else if (requestsLoadFailed)
          TextButton.icon(
            onPressed: loadRequests,
            icon: const MotionIcon(Icons.refresh),
            label: Text(l10n.financeWalletHistoryLoadError),
          )
        else if (requests.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              l10n.financeWalletNoRequests,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final request in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () =>
                    showWithdrawalRequestDetailsSheet(hostContext, request),
                child: ServicesWalletTransactionTile(
                  transaction: ServicesWalletWalletTransaction.fromRequest(request, l10n),
                  l10n: l10n,
                ),
              ),
            ),
      ],
    );
  }
}

InputDecoration servicesWalletDestinationDecoration(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );

Widget servicesWalletComplianceNote(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      children: [
        MotionIcon(Icons.security_outlined, color: AppColors.infoDark),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.servicesWalletComplianceTitle,
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.servicesWalletComplianceBody,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ServicesWalletAmountPreset extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  const ServicesWalletAmountPreset({super.key, 
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 34,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            backgroundColor:
                emphasized ? AppColors.primaryDark : AppColors.surfaceLight,
            foregroundColor:
                emphasized ? Colors.white : AppColors.textSecondary,
            textStyle:
                const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
}

class ServicesWalletWalletTransaction {
  final String amount;
  final String reference;
  final String title;
  final String detail;
  final String status;
  final IconData icon;
  final Color color;
  final Color statusColor;

  const ServicesWalletWalletTransaction({
    required this.amount,
    required this.reference,
    required this.title,
    required this.detail,
    required this.status,
    required this.icon,
    required this.color,
    required this.statusColor,
  });

  factory ServicesWalletWalletTransaction.fromRequest(
    WithdrawalRequestEntity request,
    AppLocalizations l10n,
  ) {
    final status = switch (request.status) {
      RequestStatus.pending => l10n.withdrawalDetailsStatusPending,
      RequestStatus.underInvestigation ||
      RequestStatus.frozen =>
        l10n.withdrawalDetailsStatusFrozen,
      RequestStatus.approved => l10n.withdrawalDetailsStatusApproved,
      RequestStatus.rejected => l10n.withdrawalDetailsStatusRejected,
    };
    final statusColor = switch (request.status) {
      RequestStatus.pending => AppColors.warningBorder,
      RequestStatus.underInvestigation ||
      RequestStatus.frozen =>
        AppColors.dangerLight,
      RequestStatus.approved => AppColors.successBorder,
      RequestStatus.rejected => AppColors.dangerLight,
    };
    return ServicesWalletWalletTransaction(
      amount: request.netAmount.toStringAsFixed(
        request.netAmount.truncateToDouble() == request.netAmount ? 0 : 2,
      ),
      reference: request.requestNumber,
      title: request.operationType == FinancialOperationType.withdrawal
          ? l10n.financeWalletWithdrawal
          : l10n.financeWalletDeposit,
      detail: '${request.bankName} · ${request.dateText}',
      status: status,
      icon: request.operationType == FinancialOperationType.withdrawal
          ? Icons.arrow_upward
          : Icons.arrow_downward,
      color: request.status == RequestStatus.approved
          ? AppColors.successDark
          : request.status == RequestStatus.rejected ||
                  request.status == RequestStatus.frozen ||
                  request.status == RequestStatus.underInvestigation
              ? AppColors.danger
              : AppColors.warningDark,
      statusColor: statusColor,
    );
  }
}
