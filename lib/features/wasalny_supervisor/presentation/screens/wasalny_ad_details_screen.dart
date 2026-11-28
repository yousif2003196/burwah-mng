import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:intl/intl.dart';

import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_ad_details/wasalny_ad_details_widgets.dart';

class WasalnyAdDetailsScreen extends StatelessWidget {
  final WasalnyAd ad;
  final bool isArabic;
  final Future<bool> Function(WasalnyAdStatus status) onAction;

  const WasalnyAdDetailsScreen({
    super.key,
    required this.ad,
    required this.isArabic,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = isArabic ? ad.titleAr : ad.titleEn;
    final seller = isArabic ? ad.sellerNameAr : ad.sellerNameEn;
    final description = isArabic ? ad.descriptionAr : ad.descriptionEn;
    final canTakeAction = ad.status == WasalnyAdStatus.pending;
    final statusLabel = switch (ad.status) {
      WasalnyAdStatus.pending => l10n.wasalnyAdsPendingStatus,
      WasalnyAdStatus.approved => l10n.wasalnyAdsApprovedStatus,
      WasalnyAdStatus.hidden => l10n.wasalnyAdsHiddenStatus,
      WasalnyAdStatus.rejected => l10n.wasalnyAdsRejectedStatus,
      WasalnyAdStatus.awaitingApproval => l10n.wasalnyAdsAwaitingApprovalStatus,
      WasalnyAdStatus.suspended => l10n.wasalnyAdsSuspendedStatus,
      WasalnyAdStatus.editRequested => l10n.wasalnyAdsEditRequestedStatus,
    };

    return Directionality(
      textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(l10n.wasalnyAdDetailsTitle),
          centerTitle: true,
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          leading: IconButton(
            tooltip: l10n.productBackToReview,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const MotionIcon(Icons.arrow_back_ios_new, size: 19),
          ),
          actions: [
            Padding(
              padding: EdgeInsetsDirectional.only(end: 12),
              child: CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.primaryDark,
                child:
                    MotionIcon(Icons.person_outline, color: Colors.white, size: 17),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          children: [
            if (int.tryParse(ad.id) != null) ...[
              FullDataScreen.button(
                context,
                kind: FullDataKind.usedAd,
                path: 'api/SupervisorUsed/${ad.id}',
              ),
              const SizedBox(height: 12),
            ],
            ScrollFx(child: WasalnyAdPermissionBanner(
              text:
                  canTakeAction ? l10n.wasalnyAdDetailsPermission : statusLabel,
            )),
            const SizedBox(height: 12),
            ScrollFx(child: WasalnyAdSellerCard(
              ad: ad,
              seller: seller,
              l10n: l10n,
              showContactActions: canTakeAction,
              onChat: () => _openChat(context, seller),
            )),
            const SizedBox(height: 14),
            ScrollFx(child: WasalnyAdPhotoGallery(ad: ad, l10n: l10n)),
            const SizedBox(height: 14),
            ScrollFx(child: WasalnyAdInfoPanel(
              title: l10n.wasalnyAdDetailsCategory,
              icon: Icons.category_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WasalnyAdReadOnlyValue(
                    icon: _categoryIcon(ad.categoryKey),
                    value: ad.categoryName.isNotEmpty
                        ? ad.categoryName
                        : _categoryLabel(ad.categoryKey, l10n),
                  ),
                ],
              ),
            )),
            const SizedBox(height: 14),
            ScrollFx(child: WasalnyAdInfoPanel(
              title: l10n.wasalnyAdDetailsPrice,
              icon: Icons.sell_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WasalnyAdReadOnlyValue(
                    icon: Icons.payments_outlined,
                    value:
                        '${NumberFormat('#,###').format(ad.price)} ${l10n.productWalletCurrency}',
                  ),
                ],
              ),
            )),
            const SizedBox(height: 14),
            ScrollFx(child: WasalnyAdInfoPanel(
              title: l10n.wasalnyAdDetailsDescription,
              icon: Icons.edit_note_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      description.isEmpty ? title : description,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        height: 1.7,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      MotionIcon(Icons.circle, color: AppColors.info, size: 8),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.wasalnyAdDetailsAutoCheck,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      CountText(
                        '${description.isEmpty ? title.length : description.length} ${l10n.wasalnyAdDetailsCharacters}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )),
            if (canTakeAction) ...[
              const SizedBox(height: 16),
              WasalnyAdDetailActionButton(
                key: const ValueKey('chat-or-call-action-button'),
                label: l10n.wasalnyChatOrCallSeller,
                icon: Icons.forum_outlined,
                background: AppColors.primaryDark,
                foreground: Colors.white,
                onPressed: () => _showContactOptions(context, ad, seller, l10n),
              ),
              const SizedBox(height: 8),
              WasalnyAdDetailActionButton(
                label: l10n.wasalnyAdDetailsApprove,
                icon: Icons.check_circle_outline,
                background: AppColors.primaryDark,
                foreground: Colors.white,
                onPressed: () => _submit(context, WasalnyAdStatus.approved),
              ),
              const SizedBox(height: 8),
              WasalnyAdDetailActionButton(
                label: l10n.wasalnyAdDetailsRequestEdit,
                icon: Icons.edit_note_outlined,
                background: AppColors.primaryDark,
                foreground: Colors.white,
                onPressed: () =>
                    _submit(context, WasalnyAdStatus.editRequested),
              ),
              const SizedBox(height: 8),
              WasalnyAdDetailActionButton(
                label: l10n.wasalnyAdDetailsSuspend,
                icon: Icons.pause_circle_outline,
                background: AppColors.primaryDark,
                foreground: Colors.white,
                onPressed: () => _submit(context, WasalnyAdStatus.suspended),
              ),
              const SizedBox(height: 8),
              WasalnyAdDetailActionButton(
                label: l10n.wasalnyAdDetailsReject,
                icon: Icons.cancel_outlined,
                background: AppColors.dangerBorder,
                foreground: AppColors.dangerDark,
                onPressed: () => _submit(context, WasalnyAdStatus.rejected),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A real server chat with the ad owner (closed after the decision).
  void _openChat(BuildContext context, String seller) {
    final adId = int.tryParse(ad.id);
    if (adId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdOwnerChatScreen(
          adId: adId,
          adTitle: isArabic ? ad.titleAr : ad.titleEn,
          title: seller,
        ),
      ),
    );
  }


  void _showContactOptions(
    BuildContext context,
    WasalnyAd ad,
    String seller,
    AppLocalizations l10n,
  ) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.surfaceLight,
                    child: MotionIcon(Icons.contact_phone_outlined,
                        color: AppColors.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.wasalnyContactSellerTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          seller,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                key: const ValueKey('sheet-chat-option'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                tileColor: AppColors.background,
                leading: CircleAvatar(
                  backgroundColor: AppColors.primaryDark,
                  child: MotionIcon(Icons.chat_bubble_outline,
                      color: Colors.white, size: 20),
                ),
                title: Text(
                  l10n.wasalnyChatWithSeller,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
                subtitle: Text(
                  seller,
                  style: TextStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
                trailing: const MotionIcon(Icons.arrow_forward_ios, size: 14),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openChat(context, seller);
                },
              ),
              if (ad.sellerPhone.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  tileColor: AppColors.background,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.successDark,
                    child: const Icon(Icons.call_outlined,
                        color: Colors.white, size: 20),
                  ),
                  title: Text(
                    ad.sellerPhone,
                    textDirection: ui.TextDirection.ltr,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  subtitle: Text(
                    isArabic ? 'اضغط لنسخ رقم البائع' : 'Tap to copy the number',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                  trailing: const Icon(Icons.copy_rounded, size: 16),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: ad.sellerPhone));
                    Navigator.of(sheetContext).pop();
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(isArabic ? 'اتنسخ رقم البائع' : 'Number copied'),
                    ));
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context, WasalnyAdStatus status) async {
    final success = await onAction(status);
    if (success && context.mounted) {
      Navigator.of(context).maybePop();
    }
  }

  static IconData _categoryIcon(String key) => switch (key) {
        'camera' => Icons.camera_alt_outlined,
        'console' => Icons.sports_esports_outlined,
        'laptop' => Icons.laptop_mac_outlined,
        _ => Icons.pedal_bike_outlined,
      };

  static String _categoryLabel(String key, AppLocalizations l10n) =>
      switch (key) {
        'camera' => l10n.wasalnyCategoryCamera,
        'console' => l10n.wasalnyCategoryConsole,
        'laptop' => l10n.wasalnyCategoryLaptop,
        'bicycle' => l10n.wasalnyCategoryBicycle,
        _ => 'بدون تصنيف',
      };
}
