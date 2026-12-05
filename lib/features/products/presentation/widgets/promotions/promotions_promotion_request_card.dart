import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// Callbacks of a [PromotionsPromotionRequestCard].
class PromotionCardActions {
  const PromotionCardActions({
    required this.onApprove,
    required this.onShowPaymentStatus,
    required this.onReject,
    required this.onSuspend,
    required this.onReactivate,
    required this.onTap,
    this.onOffer,
    this.onAnswerCounter,
  });

  final VoidCallback onApprove;
  final VoidCallback onShowPaymentStatus;
  final VoidCallback onReject;
  final VoidCallback onSuspend;
  final VoidCallback onReactivate;
  final VoidCallback onTap;
  final VoidCallback? onOffer;
  final void Function(bool accept)? onAnswerCounter;
}

class PromotionsPromotionRequestCard extends StatelessWidget {
  final ProductPromotionRequest request;
  final PromotionCardActions actions;
  final bool isSaving;
  final bool canRequestFinanceReview;

  const PromotionsPromotionRequestCard({super.key, 
    required this.request,
    required this.actions,
    required this.isSaving,
    this.canRequestFinanceReview = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final isPending = request.status == ProductPromotionStatus.pending;
    return InkWell(
      onTap: actions.onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.infoLight,
                  child: MotionIcon(Icons.campaign_outlined,
                      color: AppColors.ink),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic
                            ? request.productNameAr
                            : request.productNameEn,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (request.adWaiting) ...[
                        const SizedBox(height: 3),
                        Text(
                          isArabic
                              ? 'منتظر دخول بنر VIP'
                              : 'Waiting for the VIP banner',
                          style: TextStyle(
                            color: AppColors.warningBorder,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: CountText(
                        '${l10n.productSellerLabel} ${isArabic ? request.merchantNameAr : request.merchantNameEn}',
                        maxLines: 1,
 softWrap: false,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 10),
                      )),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                PromotionsStatusBadge(status: request.status, l10n: l10n),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                PromotionsDetailBadge(
                  icon: Icons.tag,
                  text: request.adReference,
                ),
                PromotionsDetailBadge(
                  icon: Icons.workspace_premium_outlined,
                  text: request.packageKey == 'premium'
                      ? l10n.productPromotionPremiumPlan
                      : l10n.productPromotionFeaturedPlan,
                ),
                PromotionsDetailBadge(
                  icon: Icons.schedule,
                  text: '${request.durationDays} ${l10n.productPromotionDays}',
                ),
                PromotionsDetailBadge(
                  icon: Icons.payments_outlined,
                  text: '${request.price} ${l10n.productWalletCurrency}',
                ),
                if ((request.paymentNote ?? '').isNotEmpty)
                  PromotionsDetailBadge(
                    icon: Icons.account_balance_wallet_outlined,
                    text: request.paymentNote!,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            CountText(
              '${l10n.productPromotionRequestedAt} ${DateFormat('yyyy/MM/dd  HH:mm').format(request.requestedAt)}',
              textDirection: ui.TextDirection.ltr,
              textAlign: TextAlign.start,
              style: TextStyle(color: AppColors.textMuted, fontSize: 10),
            ),
            if (request.decisionNote != null) ...[
              const SizedBox(height: 6),
              Text(
                '${l10n.productPromotionDecisionNote}: ${request.decisionNote}',
                style:
                    TextStyle(color: AppColors.dangerDark, fontSize: 10),
              ),
            ],
            if (actions.onOffer != null) ...[
              const SizedBox(height: 10),
              PromotionsOfferStrip(
                request: request,
                isArabic: isArabic,
                isSaving: isSaving,
                onOffer: actions.onOffer!,
                onAnswer: actions.onAnswerCounter,
              ),
            ],
            if (isPending && request.financeReviewPending) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: isSaving ? null : actions.onShowPaymentStatus,
                icon: const MotionIcon(Icons.hourglass_top, size: 17),
                label: Text(l10n.productPromotionViewPaymentStatus),
              ),
            ] else if (isPending) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isSaving ? null : actions.onShowPaymentStatus,
                icon: const MotionIcon(Icons.payments_outlined, size: 17),
                label: Text(l10n.productPromotionViewPaymentStatus),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (context.can(Permission.reject)) Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isSaving ? null : actions.onReject,
                      icon: const MotionIcon(Icons.close, size: 17),
                      label: Text(l10n.productPromotionReject),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerDark,
                        side: BorderSide(color: AppColors.dangerBorder),
                      ),
                    ),
                  ),
                  if (context.can(Permission.accept) &&
                      (request.paymentConfirmedByFinance ||
                          canRequestFinanceReview)) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: isSaving ? null : actions.onApprove,
                        icon: const MotionIcon(Icons.check, size: 17),
                        label: Text(
                          request.paymentConfirmedByFinance
                              ? l10n.productPromotionApprove
                              : l10n.wasalnyPromotionSendToFinance,
                        ),
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryDark),
                      ),
                    ),
                  ],
                ],
              ),
            ] else if (request.status == ProductPromotionStatus.active) ...[
              const SizedBox(height: 10),
              if (context.can(Permission.suspend)) OutlinedButton.icon(
                onPressed: isSaving ? null : actions.onSuspend,
                icon: const MotionIcon(Icons.pause_circle_outline, size: 17),
                label: Text(isArabic ? 'تعليق الترويج' : 'Suspend promotion'),
              ),
            ] else ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isSaving ? null : actions.onReactivate,
                icon: const MotionIcon(Icons.restart_alt, size: 17),
                label: Text(isArabic ? 'إعادة التفعيل' : 'Reactivate'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The latest duration/price offer status + a button to send a new offer, and
/// accept/reject of the counter-offer.
class PromotionsOfferStrip extends StatelessWidget {
  final ProductPromotionRequest request;
  final bool isArabic;
  final bool isSaving;
  final VoidCallback onOffer;
  final void Function(bool accept)? onAnswer;

  const PromotionsOfferStrip({super.key, 
    required this.request,
    required this.isArabic,
    required this.isSaving,
    required this.onOffer,
    required this.onAnswer,
  });

  String _price(double v) =>
      v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final offer = request.offer;
    final expired = offer != null &&
        offer.isPending &&
        offer.expiresAt != null &&
        offer.expiresAt!.isBefore(DateTime.now());
    final status = expired ? 'Expired' : offer?.status;
    final counterWaiting =
        offer != null && offer.fromUser && status == 'Pending';

    String? line;
    if (offer != null && status != 'Superseded') {
      final terms =
          '${offer.days} ${isArabic ? 'يوم' : 'days'} • ${_price(offer.price)} ${isArabic ? 'ج.م' : 'EGP'}';
      line = switch (status) {
        'Pending' when offer.fromUser =>
          isArabic ? 'عرض مضاد من العميل: $terms (الجولة ${offer.round}/3)' : 'Customer counter-offer: $terms (round ${offer.round}/3)',
        'Pending' => isArabic ? 'عرضك بانتظار رد العميل: $terms' : 'Your offer awaits the customer: $terms',
        'Accepted' => isArabic ? 'تم الاتفاق: $terms' : 'Agreed: $terms',
        'Rejected' => isArabic ? 'العرض مرفوض: $terms' : 'Offer rejected: $terms',
        'Expired' => isArabic ? 'انتهت مهلة العرض (48 ساعة): $terms' : 'Offer expired (48h): $terms',
        _ => null,
      };
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (line != null)
          Container(
            padding: const EdgeInsets.all(9),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              line + ((offer?.note ?? '').isEmpty ? '' : '\n${offer!.note}'),
              style: TextStyle(color: AppColors.ink, fontSize: 11.5),
            ),
          ),
        if (counterWaiting && onAnswer != null)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isSaving ? null : () => onAnswer!(false),
                  child: Text(isArabic ? 'رفض العرض المضاد' : 'Reject counter'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: isSaving ? null : () => onAnswer!(true),
                  child: Text(isArabic ? 'قبول العرض المضاد' : 'Accept counter'),
                ),
              ),
            ],
          ),
        if (counterWaiting) const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: isSaving ? null : onOffer,
          icon: const Icon(Icons.edit_calendar_outlined, size: 17),
          label: Text(
            offer != null && status == 'Pending' && !offer.fromUser
                ? (isArabic ? 'تعديل العرض' : 'Change offer')
                : (isArabic ? 'تعديل المدة والسعر' : 'Edit duration & price'),
          ),
        ),
      ],
    );
  }
}

class PromotionsStatusBadge extends StatelessWidget {
  final ProductPromotionStatus status;
  final AppLocalizations l10n;

  const PromotionsStatusBadge({super.key, required this.status, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final (label, color, background) = switch (status) {
      ProductPromotionStatus.pending => (
          l10n.productPromotionPending,
          AppColors.warningDark,
          AppColors.warningLight,
        ),
      ProductPromotionStatus.active => (
          l10n.productPromotionActive,
          AppColors.successDark,
          AppColors.successLight,
        ),
      ProductPromotionStatus.rejected => (
          l10n.productPromotionRejected,
          AppColors.dangerDark,
          AppColors.dangerLight,
        ),
      ProductPromotionStatus.expired => (
          l10n.productPromotionExpired,
          AppColors.textSecondary,
          AppColors.surfaceLight,
        ),
      ProductPromotionStatus.suspended => (
          l10n.localeName.startsWith('ar') ? 'معلّق' : 'Suspended',
          AppColors.warningDark,
          AppColors.warningLight,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class PromotionsDetailBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  const PromotionsDetailBadge({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(icon, color: AppColors.infoDark, size: 13),
          const SizedBox(width: 4),
          Text(text,
              style:
                  TextStyle(color: AppColors.textSecondary, fontSize: 9)),
        ],
      ),
    );
  }
}
