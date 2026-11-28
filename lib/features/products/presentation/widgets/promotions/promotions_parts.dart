import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

enum PromotionsPromotionFilter { pending, active, completed, all }

class PromotionsVipLimitCard extends StatelessWidget {
  const PromotionsVipLimitCard({super.key, 
    required this.isArabic,
    required this.vipLimit,
    required this.vipRunning,
    required this.vipWaiting,
  });

  final bool isArabic;
  final int? vipLimit;
  final int vipRunning;
  final int vipWaiting;

  @override
  Widget build(BuildContext context) {
    final limit = vipLimit;
    if (!promotionsRemote || limit == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic
                ? 'الحد الأقصى لإعلانات VIP في البنر'
                : 'Maximum VIP ads in the banner',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? '$vipRunning معروض + $vipWaiting منتظر. الإعلان المنتظر تبدأ مدته عند دخول البنر.'
                : '$vipRunning shown + $vipWaiting waiting. A waiting ad\'s days start when it enters the banner.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 8),
          Text(
            isArabic
                ? 'الحد الحالي: $limit (للعرض فقط، يعدّله رئيس المشرفين)'
                : 'Current limit: $limit (view only, set by the head of supervisors)',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class PromotionsIntro extends StatelessWidget {
  const PromotionsIntro({super.key, 
    required this.l10n,
    required this.isWasalny,
  });

  final AppLocalizations l10n;
  final bool isWasalny;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        boxShadow: AppColors.blueGlow,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AppPalette.overlay22FFFFFF,
            child: MotionIcon(Icons.workspace_premium_outlined, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isWasalny
                      ? l10n.wasalnyPromotionTitle
                      : l10n.productPromotionTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isWasalny
                      ? l10n.wasalnyPromotionSubtitle
                      : l10n.productPromotionSubtitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The real backend after a successful sign-in (new products supervisor or
/// Wasalny supervisor; the server filters requests by ad type: used / not
/// used).
bool get promotionsRemote => AuthSession.isSignedIn;

Widget promotionsPlanInfo(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.cardBorder),
    ),
    child: Row(
      children: [
        MotionIcon(Icons.info_outline, color: AppColors.infoDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            l10n.productPromotionPlanInfo,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ),
      ],
    ),
  );
}

String promotionsFilterLabel(PromotionsPromotionFilter filter, AppLocalizations l10n) =>
    switch (filter) {
      PromotionsPromotionFilter.all => l10n.productPromotionFilterAll,
      PromotionsPromotionFilter.pending => l10n.productPromotionPending,
      PromotionsPromotionFilter.active => l10n.productPromotionActive,
      PromotionsPromotionFilter.completed =>
        l10n.localeName.startsWith('ar') ? 'الأرشيف' : 'Archive',
    };

String promotionsTitle(ProductPromotionRequest request, bool isArabic) =>
    isArabic ? request.productNameAr : request.productNameEn;

class PromotionsPromotionRejectDialog extends StatefulWidget {
  final AppLocalizations l10n;

  const PromotionsPromotionRejectDialog({super.key, required this.l10n});

  @override
  State<PromotionsPromotionRejectDialog> createState() => _PromotionRejectDialogState();
}

class _PromotionRejectDialogState extends State<PromotionsPromotionRejectDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.productPromotionRejectTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        decoration: InputDecoration(
          hintText: l10n.productPromotionRejectReasonHint,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.productCancelAction),
        ),
        FilledButton(
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.isNotEmpty) Navigator.pop(context, reason);
          },
          child: Text(l10n.productPromotionConfirmReject),
        ),
      ],
    );
  }
}

class PromotionsSummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;

  const PromotionsSummaryCard({super.key, 
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 92,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: tint,
            child: MotionIcon(icon, color: AppColors.ink, size: 15),
          ),
          const Spacer(),
          CountText(value,
              style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.bold)),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
          ),
        ],
      ),
    );
  }
}
