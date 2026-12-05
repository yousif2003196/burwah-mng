import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

class WasalnyAdCard extends StatelessWidget {
  final WasalnyAd ad;
  final VoidCallback onApprove;
  final VoidCallback onRequestEdit;
  final VoidCallback onReject;
  final VoidCallback onSuspend;
  final VoidCallback onRestore;
  final VoidCallback onOpen;

  const WasalnyAdCard({super.key, 
    required this.ad,
    required this.onApprove,
    required this.onRequestEdit,
    required this.onReject,
    required this.onSuspend,
    required this.onRestore,
    required this.onOpen,
  });

  bool get _isPending =>
      ad.status == WasalnyAdStatus.pending ||
      ad.status == WasalnyAdStatus.awaitingApproval;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final statusLabel = switch (ad.status) {
      WasalnyAdStatus.pending => l10n.wasalnyAdsPendingStatus,
      WasalnyAdStatus.approved => l10n.wasalnyAdsApprovedStatus,
      WasalnyAdStatus.hidden => l10n.wasalnyAdsHiddenStatus,
      WasalnyAdStatus.rejected => l10n.wasalnyAdsRejectedStatus,
      WasalnyAdStatus.awaitingApproval => l10n.wasalnyAdsAwaitingApprovalStatus,
      WasalnyAdStatus.suspended => l10n.wasalnyAdsSuspendedStatus,
      WasalnyAdStatus.editRequested => l10n.wasalnyAdsEditRequestedStatus,
    };
    final title = isArabic ? ad.titleAr : ad.titleEn;
    final seller = isArabic ? ad.sellerNameAr : ad.sellerNameEn;
    final city = isArabic ? ad.cityAr : ad.cityEn;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
                color: AppPalette.overlay12000000, blurRadius: 7, offset: Offset(0, 3)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: _Pill(
                    label: statusLabel,
                    color: ad.status == WasalnyAdStatus.rejected ||
                            ad.status == WasalnyAdStatus.suspended ||
                            ad.status == WasalnyAdStatus.editRequested
                        ? AppColors.textSecondary
                        : AppColors.primaryDark,
                    background: ad.status == WasalnyAdStatus.rejected ||
                            ad.status == WasalnyAdStatus.suspended ||
                            ad.status == WasalnyAdStatus.editRequested
                        ? AppColors.surfaceHighlight
                        : AppColors.infoBorder,
                  ),
                ),
                const Spacer(),
                _Pill(
                  label: '#${ad.reference}',
                  color: AppColors.textSecondary,
                  background: AppColors.surfaceLight,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        seller,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      if (ad.isSellerPremium) ...[
                        const SizedBox(height: 5),
                        _PremiumCustomerBadge(l10n: l10n),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$city • ${DateFormat('HH:mm').format(ad.submittedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          CountText(
                            '${NumberFormat('#,###').format(ad.price)} ${l10n.productWalletCurrency}',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: MotionIcon(
                    switch (ad.categoryKey) {
                      'camera' => Icons.camera_alt_outlined,
                      'console' => Icons.sports_esports_outlined,
                      'laptop' => Icons.laptop_mac_outlined,
                      _ => Icons.pedal_bike_outlined,
                    },
                    color: AppColors.ink,
                    size: 38,
                  ),
                ),
              ],
            ),
            if (ad.decisionNote != null) ...[
              const SizedBox(height: 10),
              Text(
                '${l10n.wasalnyAdsReason}: ${ad.decisionNote}',
                style: TextStyle(
                  color: AppColors.dangerDark,
                  fontSize: 11,
                ),
              ),
            ],
            if (_isPending) ...[
              const SizedBox(height: 12),
              Column(
                children: [
                  Row(
                    children: [
                      if (context.can(Permission.hold)) Expanded(
                        child: _ActionButton(
                          label: l10n.wasalnyAdDetailsRequestEdit,
                          icon: Icons.edit_note_outlined,
                          background: AppColors.surfaceLight,
                          foreground: AppColors.textSecondary,
                          onPressed: onRequestEdit,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (context.can(Permission.reject)) Expanded(
                        child: _ActionButton(
                          label: l10n.wasalnyAdsRejectAction,
                          icon: Icons.cancel_outlined,
                          background: AppColors.dangerBorder,
                          foreground: AppColors.dangerDark,
                          onPressed: onReject,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (context.can(Permission.suspend)) Expanded(
                        child: _ActionButton(
                          label: l10n.wasalnyAdsSuspendAction,
                          icon: Icons.pause_circle_outline,
                          background: AppColors.warningBorder,
                          foreground: AppColors.warningDark,
                          onPressed: onSuspend,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (context.can(Permission.accept)) Expanded(
                        child: _ActionButton(
                          label: l10n.wasalnyAdsAcceptAction,
                          icon: Icons.check_circle_outline,
                          background: AppColors.primaryDark,
                          foreground: Colors.white,
                          onPressed: onApprove,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRestore,
                icon: const MotionIcon(Icons.restart_alt, size: 17),
                label: Text(isArabic ? 'إعادة للمراجعة' : 'Return to review'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final Color background;

  const _Pill({
    required this.label,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
}

class _PremiumCustomerBadge extends StatelessWidget {
  final AppLocalizations l10n;

  const _PremiumCustomerBadge({required this.l10n});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.warningBorder,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MotionIcon(Icons.workspace_premium,
                size: 13, color: AppColors.warningDark),
            const SizedBox(width: 4),
            Text(
              l10n.wasalnyPremiumCustomer,
              style: TextStyle(
                color: AppColors.warningDark,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: MotionIcon(icon, size: 15),
          label: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      );
}
