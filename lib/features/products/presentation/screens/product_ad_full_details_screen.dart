import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/features/products/data/datasources/product_category_api_data_source.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/ad_full_details/ad_full_details_parts.dart';
import 'package:barwah_app/features/products/presentation/widgets/ad_full_details/ad_full_details_photo_gallery.dart';

class ProductAdFullDetailsScreen extends StatefulWidget {
  final ProductReview product;
  final bool isArabic;
  final Future<void> Function(
    ProductReview editedProduct,
    ProductReviewStatus status,
  ) onSubmit;

  const ProductAdFullDetailsScreen({
    super.key,
    required this.product,
    required this.isArabic,
    required this.onSubmit,
  });

  @override
  State<ProductAdFullDetailsScreen> createState() =>
      _ProductAdFullDetailsScreenState();
}

class _ProductAdFullDetailsScreenState
    extends State<ProductAdFullDetailsScreen> {
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;
  late ProductCategory _category;
  late ProductCondition _condition;
  int? _categoryId;
  String? _selectedCategoryName;

  List<ProductCategoryOption> get _realCategories {
    if (widget.product.categoryId == null) return const [];
    try {
      return sl<ProductCategoryApiDataSource>().items;
    } catch (_) {
      return const [];
    }
  }
  int _selectedPhotoIndex = 0;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _priceController = TextEditingController(
      text: adFullDetailsDigitsForLocale(
        widget.isArabic ? product.priceAr : product.priceEn,
        widget.isArabic,
      ),
    );
    _descriptionController = TextEditingController(
      text: widget.isArabic ? product.descriptionAr : product.descriptionEn,
    );
    _category = product.category;
    _categoryId = product.categoryId;
    _selectedCategoryName = product.categoryName;
    _condition = product.condition;
  }

  @override
  void dispose() {
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final product = widget.product;
    final title = widget.isArabic ? product.titleAr : product.titleEn;
    final merchant =
        widget.isArabic ? product.merchantNameAr : product.merchantNameEn;
    final isPending = product.status == ProductReviewStatus.pending;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(l10n.productFullDetailsTitle),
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        children: [
          if (int.tryParse(product.id) != null) ...[
            FullDataScreen.button(
              context,
              kind: FullDataKind.newAd,
              path: 'api/SupervisorForAd/ad/${product.id}',
            ),
            const SizedBox(height: 12),
          ],
          ScrollFx(child: AdFullDetailsSectionTitle(title: l10n.productPhotoDocumentationTitle, icon: Icons.photo_library_outlined, product: widget.product)),
          if (product.isFeatured) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: adFullDetailsFeaturedBadge(l10n.productFeaturedBadge),
            ),
          ],
          const SizedBox(height: 8),
          ScrollFx(child: AdFullDetailsPhotoGallery(l10n: l10n, product: product, openPhotoViewer: _openPhotoViewer, selectedPhotoIndex: _selectedPhotoIndex, isArabic: widget.isArabic, hostContext: context)),
          const SizedBox(height: 10),
          ScrollFx(child: _photoThumbnails(product)),
          const SizedBox(height: 16),
          if (product.details.isNotEmpty) ...[
            ScrollFx(child: AdFullDetailsAdInfoCard(product: product, productValue: widget.product)),
            const SizedBox(height: 16),
          ],
          if (AuthSession.isSignedIn && int.tryParse(product.id) != null) ...[
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AdOwnerChatScreen(
                    adId: int.parse(product.id),
                    adTitle: product.titleAr,
                  ),
                ),
              ),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('محادثة صاحب الإعلان'),
            ),
            const SizedBox(height: 16),
          ],
          ScrollFx(child: AdFullDetailsInquiryCard(l10n: l10n, showInquiry: _showInquiry, hostContext: context)),
          const SizedBox(height: 16),
          ScrollFx(child: _editAdCard(l10n, product, title, merchant)),
          const SizedBox(height: 16),
          ScrollFx(child: adFullDetailsAdHistoryCard(l10n)),
          const SizedBox(height: 12),
          ScrollFx(child: adFullDetailsPermissionNotice(l10n)),
          const SizedBox(height: 12),
          ScrollFx(child: adFullDetailsFinalDecisionNotice(l10n)),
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
                        child: SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () => _submit(ProductReviewStatus.rejected),
                            icon: const MotionIcon(Icons.cancel_outlined, size: 17),
                            label: Text(l10n.productRejectAction),
                            style: FilledButton.styleFrom(
                              foregroundColor: AppColors.dangerDark,
                              backgroundColor: AppColors.dangerBorder,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () => _submit(ProductReviewStatus.hidden),
                            icon: const MotionIcon(Icons.visibility_off_outlined,
                                size: 17),
                            label: Text(l10n.productHideAction),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () => _submit(ProductReviewStatus.suspended),
                            icon: const MotionIcon(Icons.pause_circle_outline,
                                size: 18),
                            label: Text(l10n.productSuspendAction),
                            style: FilledButton.styleFrom(
                              foregroundColor: AppColors.warningDark,
                              backgroundColor: AppColors.warningBorder,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : () => _submit(ProductReviewStatus.approved),
                      icon: _isSubmitting
                          ? const SizedBox.square(
                              dimension: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const MotionIcon(Icons.check_circle, size: 19),
                      label: Text(l10n.productApproveAndPublishNow),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),
                ]
              : [
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : () => _submit(ProductReviewStatus.pending),
                      icon: const MotionIcon(Icons.restart_alt),
                      label: Text(widget.isArabic
                          ? 'إعادة للمراجعة'
                          : 'Return to review'),
                    ),
                  ),
                ],
        ),
      ),
    );
  }

  void _openPhotoViewer(ProductReview product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: PageView.builder(
            controller: PageController(initialPage: _selectedPhotoIndex),
            itemCount: product.imageUrls.length,
            itemBuilder: (_, i) => InteractiveViewer(
              child: Center(
                child: Image.network(product.imageUrls[i], fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoThumbnails(ProductReview product) {
    return SizedBox(
      height: 70,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: product.imageUrls.isNotEmpty ? product.imageUrls.length : product.photoCount,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) => InkWell(
          onTap: () => setState(() => _selectedPhotoIndex = index),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 74,
            decoration: BoxDecoration(
              color: index.isEven
                  ? AppColors.cardBorder
                  : AppColors.cardBorder,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _selectedPhotoIndex == index
                    ? AppColors.info
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: index < product.imageUrls.length
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      product.imageUrls[index],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
                  )
                : MotionIcon(
                    index % 3 == 0
                        ? Icons.receipt_long_outlined
                        : adFullDetailsIcon(product.imageKind),
                    color: AppColors.ink.withValues(alpha: 0.72),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _editAdCard(
    AppLocalizations l10n,
    ProductReview product,
    String title,
    String merchant,
  ) {
    return adFullDetailsWhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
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
              MotionIcon(
                Icons.person_pin_circle_outlined,
                color: AppColors.textSecondary,
                size: 17,
              ),
            ],
          ),
          CountText(
            '${l10n.productSellerLabel} $merchant',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 14),
          adFullDetailsFieldLabel(l10n.productApprovedCategory, required: true),
          const SizedBox(height: 5),
          if (_realCategories.isNotEmpty)
            DropdownButtonFormField<int>(
              initialValue: _realCategories.any((c) => c.id == _categoryId)
                  ? _categoryId
                  : null,
              decoration: adFullDetailsInputDecoration(),
              items: _realCategories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _categoryId = value;
                  _selectedCategoryName =
                      _realCategories.firstWhere((c) => c.id == value).name;
                });
              },
            )
          else
            DropdownButtonFormField<ProductCategory>(
              initialValue: _category,
              decoration: adFullDetailsInputDecoration(),
              items: ProductCategory.values
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(adFullDetailsCategoryName(category, l10n)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
          const SizedBox(height: 13),
          adFullDetailsFieldLabel(l10n.productDetailsPrice, required: true),
          const SizedBox(height: 5),
          TextFormField(
            controller: _priceController,
            keyboardType: TextInputType.number,
            decoration: adFullDetailsInputDecoration(
              suffix: Text(widget.isArabic ? 'ج.م' : 'EGP'),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: adFullDetailsFieldLabel(l10n.productDescriptionAndCondition,
                    required: true),
              ),
              Text(
                l10n.productWarrantyLabel,
                style: TextStyle(
                  color: AppColors.info,
                  fontSize: 9,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          DropdownButtonFormField<ProductCondition>(
            initialValue: _condition,
            decoration: adFullDetailsInputDecoration(),
            items: ProductCondition.values
                .map(
                  (condition) => DropdownMenuItem(
                    value: condition,
                    child: Text(adFullDetailsConditionName(condition, l10n)),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _condition = value);
            },
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('product-ad-description'),
            controller: _descriptionController,
            minLines: 4,
            maxLines: 6,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: adFullDetailsInputDecoration(
              hint: l10n.productDescriptionHint,
              counterText: '',
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.productDescriptionCharacterCount(
                _descriptionController.text.length,
              ),
              style: TextStyle(
                color: AppColors.info,
                fontSize: 9,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            l10n.productDescriptionSafetyCheck,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit(ProductReviewStatus status) async {
    if (_isSubmitting) return;
    final price = _priceController.text.trim();
    final description = _descriptionController.text.trim();
    if (price.isEmpty || description.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.productRequiredFieldsError)),
      );
      return;
    }

    final normalizedPrice =
        price.replaceAll(',', '').replaceAll('٬', '').replaceAll('٫', '.');
    if (double.tryParse(adFullDetailsDigitsForLocale(normalizedPrice, false)) == null) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.productInvalidPriceError)),
      );
      return;
    }

    final localizedPrice = widget.isArabic ? '$price ج.م' : 'EGP $price';
    final updatedProduct = widget.product.copyWith(
      category: _category,
      categoryId: _categoryId,
      categoryName: _selectedCategoryName,
      condition: _condition,
      priceAr: widget.isArabic ? localizedPrice : widget.product.priceAr,
      priceEn: widget.isArabic ? widget.product.priceEn : localizedPrice,
      descriptionAr:
          widget.isArabic ? description : widget.product.descriptionAr,
      descriptionEn:
          widget.isArabic ? widget.product.descriptionEn : description,
    );

    setState(() => _isSubmitting = true);
    try {
      await widget.onSubmit(updatedProduct, status);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showInquiry(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final controller = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.productSellerInquiryTitle),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: l10n.productInquiryMessageHint,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.productCancelAction),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  Navigator.pop(dialogContext);
                }
              },
              child: Text(l10n.productSendInquiry),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }
}
