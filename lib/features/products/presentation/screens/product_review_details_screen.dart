import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/data/datasources/product_escalation_store.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/review_details/review_details_parts.dart';
import 'package:barwah_app/features/products/presentation/widgets/review_details/review_details_product_summary.dart';

class ProductReviewDetailsScreen extends StatefulWidget {
  final ProductReview product;
  final bool isArabic;
  final Future<void> Function(
    ProductReview product,
    ProductReviewStatus status,
  ) onSubmit;

  /// Fetches the full details (specs, quantity and seller) to replace the list
  /// data as soon as they arrive.
  final Future<ProductReview?> Function()? loadFullDetails;

  /// Asks the advertiser to edit, with the reason; returns true when sent.
  final Future<bool> Function(String reason)? onRequestEdit;

  const ProductReviewDetailsScreen({
    super.key,
    required this.product,
    required this.isArabic,
    required this.onSubmit,
    this.loadFullDetails,
    this.onRequestEdit,
  });

  @override
  State<ProductReviewDetailsScreen> createState() =>
      _ProductReviewDetailsScreenState();
}

class _ProductReviewDetailsScreenState
    extends State<ProductReviewDetailsScreen> {
  ProductReview? _fullProduct;

  @override
  void initState() {
    super.initState();
    _loadFullDetails();
  }

  Future<void> _loadFullDetails() async {
    final load = widget.loadFullDetails;
    if (load == null) return;
    final full = await load();
    if (full != null && mounted) setState(() => _fullProduct = full);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final product = _fullProduct ?? widget.product;
    final title = widget.isArabic ? product.titleAr : product.titleEn;
    final merchant =
        widget.isArabic ? product.merchantNameAr : product.merchantNameEn;
    final price = widget.isArabic ? product.priceAr : product.priceEn;
    final isPending = product.status == ProductReviewStatus.pending;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(l10n.productDetailsAppBarTitle),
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
              child: MotionIcon(Icons.person_outline, color: Colors.white, size: 17),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        children: [
          ScrollFx(child: reviewDetailsReviewStatusStrip(l10n, product)),
          const SizedBox(height: 12),
          ScrollFx(child: ReviewDetailsProductSummary(l10n: l10n, product: product, title: title, merchant: merchant, price: price, isArabic: widget.isArabic, onSubmit: widget.onSubmit, hostContext: context)),
          const SizedBox(height: 14),
          ScrollFx(child: reviewDetailsAuditChecklist(l10n)),
          const SizedBox(height: 14),
          ScrollFx(child: reviewDetailsInstantPublishingNotice(l10n)),
          const SizedBox(height: 14),
          ScrollFx(child: ProductHeadEscalationCard(
            kind: isPending
                ? ProductEscalationKind.product
                : ProductEscalationKind.unblock,
            refId: product.reference,
            title: title,
            subject: '${widget.isArabic ? 'التاجر' : 'Merchant'}: $merchant',
            isArabic: widget.isArabic,
          )),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: isPending
              ? [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => widget.onSubmit(
                              product, ProductReviewStatus.rejected),
                          icon: const MotionIcon(Icons.cancel_outlined, size: 17),
                          label: Text(l10n.productRejectAction),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => widget.onSubmit(
                              product, ProductReviewStatus.hidden),
                          icon: const MotionIcon(Icons.visibility_off_outlined,
                              size: 17),
                          label: Text(l10n.productHideAction),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => widget.onSubmit(
                              product, ProductReviewStatus.suspended),
                          icon:
                              const MotionIcon(Icons.pause_circle_outline, size: 17),
                          label: Text(l10n.productSuspendAction),
                        ),
                      ),
                    ],
                  ),
                  if (widget.onRequestEdit != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _requestEdit,
                        icon: const MotionIcon(Icons.edit_note_outlined, size: 18),
                        label: Text(widget.isArabic
                            ? 'طلب تعديل من المعلن'
                            : 'Ask the seller to edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warningDark,
                          side: BorderSide(color: AppColors.warningBorder),
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => widget.onSubmit(
                          product, ProductReviewStatus.approved),
                      icon: const MotionIcon(Icons.verified_outlined, size: 20),
                      label: Text(l10n.productApproveAndPublishNow),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ]
              : [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () =>
                          widget.onSubmit(product, ProductReviewStatus.pending),
                      icon: const MotionIcon(Icons.restart_alt),
                      label: Text(widget.isArabic
                          ? 'إعادة للمراجعة'
                          : 'Return to review'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const MotionIcon(Icons.arrow_forward, size: 18),
                    label: Text(l10n.productBackToReview),
                  ),
                ],
        ),
      ),
    );
  }

  Future<void> _requestEdit() async {
    final send = widget.onRequestEdit;
    if (send == null) return;
    final controller = TextEditingController();
    String? error;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text(widget.isArabic ? 'طلب تعديل من المعلن' : 'Ask the seller to edit'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: widget.isArabic
                  ? 'إيه المطلوب يتعدل؟ (الصور، السعر، الوصف...)'
                  : 'What should be changed?',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(widget.isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.length < 3) {
                  setDialogState(() => error = widget.isArabic ? 'اكتب المطلوب تعديله' : 'Required');
                  return;
                }
                Navigator.pop(dialogContext, text);
              },
              child: Text(widget.isArabic ? 'إرسال' : 'Send'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    final sent = await send(reason);
    if (sent && mounted) Navigator.of(context).maybePop();
  }

}
