import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_orders_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_supervisor_audit_event.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_conversation_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_pending_operations_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class MerchantDetailsActionButtons extends StatelessWidget {
  const MerchantDetailsActionButtons({super.key, 
    required this.l10n,
    required this.serverId,
    required this.merchant,
    required this.isSuspended,
    required this.liftMerchantSuspension,
    required this.showSuspensionSheet,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final int? serverId;
  final MerchantEntity merchant;
  final bool isSuspended;
  final Future<void> Function() liftMerchantSuspension;
  final Future<void> Function() showSuspensionSheet;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: serverId != null
              ? merchantDetailsActionButton(
                  'طلبات التاجر',
                  Icons.receipt_long_outlined,
                  AppColors.dangerBorder,
                  AppColors.dangerDark,
                  () => Navigator.of(hostContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MerchantOrdersScreen(
                        merchantId: serverId!,
                        merchantName: merchant.getName(l10n.localeName.startsWith('ar')),
                      ),
                    ),
                  ),
                )
              : merchantDetailsActionButton(
                  l10n.merchantInfoPendingOperations,
                  Icons.pause,
                  AppColors.dangerBorder,
                  AppColors.dangerDark,
                  () => Navigator.of(hostContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          MerchantPendingOperationsScreen(merchant: merchant),
                    ),
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: merchantDetailsActionButton(
            isSuspended
                ? l10n.merchantUnsuspendAction
                : l10n.merchantInfoSuspendTemporarily,
            isSuspended
                ? Icons.play_circle_outline
                : Icons.warning_amber_rounded,
            isSuspended ? AppColors.successDark : AppColors.warning,
            isSuspended ? Colors.white : AppColors.primaryDark,
            isSuspended ? liftMerchantSuspension : showSuspensionSheet,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: merchantDetailsActionButton(
            l10n.merchantInfoMessageMerchant,
            Icons.chat_bubble_outline,
            AppColors.primaryDark,
            Colors.white,
            () => Navigator.of(hostContext).push(
              MaterialPageRoute<void>(
                // A server merchant gets a real chat; demo mode is local.
                builder: (_) => serverId != null
                    ? AdOwnerChatScreen(
                        adId: 0,
                        openPath: ApiEndpoints.merchantChat(serverId!),
                        title: merchant.getName(l10n.localeName.startsWith('ar')),
                        subtitle: l10n.localeName.startsWith('ar') ? 'تاجر' : 'Merchant',
                      )
                    : MerchantConversationScreen(merchant: merchant),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class MerchantDetailsInvestigationHistoryCard extends StatelessWidget {
  const MerchantDetailsInvestigationHistoryCard({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.merchantAuditEvents,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final List<MerchantSupervisorAuditEvent> merchantAuditEvents;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: merchantDetailsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isArabic
                ? 'سجل التحقيقات والإجراءات'
                : 'Investigation & action history',
            style: TextStyle(
                fontWeight: FontWeight.bold, color: AppColors.ink),
          ),
          const SizedBox(height: 8),
          if (merchantAuditEvents.isEmpty)
            Text(
              isArabic
                  ? 'لا توجد إجراءات رقابية مسجلة لهذا التاجر حتى الآن.'
                  : 'No supervisory actions have been recorded for this merchant yet.',
              style:
                  TextStyle(color: AppColors.textSecondary, fontSize: 12),
            )
          else
            ...merchantAuditEvents.map((event) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: MotionIcon(Icons.policy_outlined,
                      color: AppColors.ink),
                  title: Text(event.action,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${event.details}\n${MaterialLocalizations.of(context).formatMediumDate(event.occurredAt)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(event.occurredAt))}'),
                  isThreeLine: true,
                )),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? 'يعرض هذا السجل الإجراءات المحفوظة في التطبيق على هذا الجهاز.'
                : 'This history includes actions saved locally on this device.',
            style:
                TextStyle(color: AppColors.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

/// Commission is set by the executive manager only (general + per
/// merchant); shown here for display.
class MerchantDetailsSettingsCard extends StatelessWidget {
  const MerchantDetailsSettingsCard({super.key, 
    required this.l10n,
    required this.merchant,
    required this.commissionType,
    required this.commissionLabel,
  });

  final AppLocalizations l10n;
  final MerchantEntity merchant;
  final String commissionType;
  final String commissionLabel;

  @override
  Widget build(BuildContext context) {
    final label = merchant.commissionLabel ??
        (commissionType == 'default' ? 'العمولة العامة: $commissionLabel' : commissionLabel);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: merchantDetailsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          merchantDetailsSectionHeading('عمولة المنصة على التاجر', Icons.payments_outlined),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                MotionIcon(Icons.check_circle_outline, color: AppColors.info, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              MotionIcon(Icons.lock_outline, color: AppColors.textSecondary, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'العمولة بتتخصم من كل طلب قبل ما الفلوس تنزل محفظة التاجر، والمدير التنفيذي هو اللي بيحددها.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class MerchantDetailsBusinessInfoCard extends StatelessWidget {
  const MerchantDetailsBusinessInfoCard({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.merchant,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final MerchantEntity merchant;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: merchantDetailsCardDecoration(),
      child: Column(
        children: [
          merchantDetailsSectionHeading(
            l10n.merchantInfoVerification,
            Icons.badge_outlined,
          ),
          const SizedBox(height: 14),
          merchantDetailsInfoRow(
            Icons.lock_outline,
            l10n.merchantInfoOwner,
            (isArabic ? merchant.ownerName : merchant.ownerNameEn) ??
                l10n.merchantInfoNotProvided,
          ),
          merchantDetailsInfoRow(
            Icons.phone_outlined,
            l10n.merchantInfoPhone,
            merchant.contactPhone ?? l10n.merchantInfoNotProvided,
          ),
          merchantDetailsInfoRow(
            Icons.email_outlined,
            l10n.merchantInfoEmail,
            merchant.contactEmail ?? l10n.merchantInfoNotProvided,
          ),
          merchantDetailsInfoRow(
            Icons.calendar_today_outlined,
            l10n.merchantInfoJoinedDate,
            (isArabic ? merchant.joinedDate : merchant.joinedDateEn) ??
                l10n.merchantInfoNotProvided,
          ),
        ],
      ),
    );
  }
}

Widget merchantDetailsActionButton(
  String title,
  IconData icon,
  Color background,
  Color foreground,
  VoidCallback onPressed,
) {
  return SizedBox(
    height: 52,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          MotionIcon(icon, size: 16),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    ),
  );
}

String merchantDetailsNum(double v) => v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

Widget merchantDetailsSectionHeading(
  String title,
  IconData icon, {
  String? trailing,
  VoidCallback? onTrailingTap,
}) {
  return Row(
    children: [
      MotionIcon(icon, color: AppColors.ink, size: 18),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        Flexible(
          child: InkWell(
            onTap: onTrailingTap,
            borderRadius: BorderRadius.circular(18),
            child: merchantDetailsBadge(
              trailing,
              AppColors.infoLight,
              AppColors.info,
            ),
          ),
        ),
      ],
    ],
  );
}

Widget merchantDetailsInfoRow(IconData icon, String title, String value) {
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: AppColors.surfaceHighlight,
          child: MotionIcon(icon, size: 16, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                textAlign: TextAlign.start,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9,
                ),
              ),
              const SizedBox(height: 2),
              CountText(
                value,
                textAlign: TextAlign.start,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget merchantDetailsBadge(String text, Color background, Color foreground) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: foreground,
        fontSize: 9,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

BoxDecoration merchantDetailsCardDecoration() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.cardBorder),
    );

String merchantDetailsAdvertisementStatusLabel(
  AppLocalizations l10n,
  MerchantAdvertisementStatus status,
) =>
    switch (status) {
      MerchantAdvertisementStatus.approved => l10n.merchantInfoAdApproved,
      MerchantAdvertisementStatus.awaitingFinance =>
        l10n.adsPremiumWaitingFinance,
      MerchantAdvertisementStatus.awaitingManagement =>
        l10n.adsPremiumWaitingManagement,
      MerchantAdvertisementStatus.underReview =>
        l10n.merchantInfoAdUnderReview,
      MerchantAdvertisementStatus.rejected => l10n.merchantInfoAdRejected,
      MerchantAdvertisementStatus.frozen => l10n.merchantInfoAdFrozen,
      MerchantAdvertisementStatus.hidden => l10n.merchantInfoAdHidden,
    };

Color merchantDetailsAdvertisementStatusBackground(
  MerchantAdvertisementStatus status,
) =>
    switch (status) {
      MerchantAdvertisementStatus.approved => AppColors.successBorder,
      MerchantAdvertisementStatus.awaitingFinance ||
      MerchantAdvertisementStatus.awaitingManagement =>
        AppColors.infoLight,
      MerchantAdvertisementStatus.underReview => AppColors.warningBorder,
      MerchantAdvertisementStatus.rejected => AppColors.dangerLight,
      MerchantAdvertisementStatus.frozen => AppColors.surfaceHighlight,
      MerchantAdvertisementStatus.hidden => AppColors.surfaceHighlight,
    };

Color merchantDetailsAdvertisementStatusForeground(
  MerchantAdvertisementStatus status,
) =>
    switch (status) {
      MerchantAdvertisementStatus.approved => AppColors.success,
      MerchantAdvertisementStatus.awaitingFinance ||
      MerchantAdvertisementStatus.awaitingManagement =>
        AppColors.info,
      MerchantAdvertisementStatus.underReview => AppColors.warningDark,
      MerchantAdvertisementStatus.rejected => AppColors.danger,
      MerchantAdvertisementStatus.frozen => AppColors.warningDark,
      MerchantAdvertisementStatus.hidden => AppColors.textSecondary,
    };
