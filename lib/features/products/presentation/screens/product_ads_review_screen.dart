import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_cubit.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_state.dart';
import 'package:barwah_app/features/products/presentation/screens/product_review_details_screen.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_review_dialogs.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/ads_review/ads_review_filters.dart';
import 'package:barwah_app/features/products/presentation/widgets/ads_review/ads_review_product_card.dart';
import 'package:barwah_app/features/products/presentation/widgets/ads_review/ads_review_summary.dart';

class ProductAdsReviewScreen extends StatefulWidget {
  const ProductAdsReviewScreen({super.key});

  @override
  State<ProductAdsReviewScreen> createState() => _ProductAdsReviewScreenState();
}

class _ProductAdsReviewScreenState extends State<ProductAdsReviewScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchive = false;

  /// Status filter inside the archive (null = all statuses).
  ProductReviewStatus? _archiveStatus;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return BlocBuilder<ProductReviewCubit, ProductReviewState>(
      builder: (context, state) {
        if (state is ProductReviewLoading || state is ProductReviewInitial) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is ProductReviewError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MotionIcon(Icons.error_outline, color: AppColors.danger),
                  const SizedBox(height: 8),
                  Text(
                    state.failure == ProductReviewFailure.loading
                        ? l10n.productReviewLoadError
                        : l10n.productReviewUpdateError,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        context.read<ProductReviewCubit>().loadReviews(),
                    child: Text(l10n.retryLoadMerchants),
                  ),
                ],
              ),
            ),
          );
        }
        if (state is! ProductReviewLoaded) {
          return const SizedBox.shrink();
        }

        return BrandRefreshIndicator(
          onRefresh: () => context.read<ProductReviewCubit>().refresh(),
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            ScrollFx(child: AdsReviewSummary(state: state, l10n: l10n)),
            const SizedBox(height: 12),
            ScrollFx(child: AdsReviewSearchBar(l10n: l10n, searchController: _searchController, hostContext: context)),
            const SizedBox(height: 10),
            ScrollFx(child: AdsReviewCategoryFilters(state: state, l10n: l10n, pendingCategoryIdCount: _pendingCategoryIdCount, pendingCategoryCount: _pendingCategoryCount, hostContext: context)),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(isArabic ? 'قيد المراجعة' : 'Pending review'),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.adsArchiveTitle),
                ),
              ],
              selected: {_showArchive},
              onSelectionChanged: (selection) =>
                  setState(() => _showArchive = selection.first),
            ),
            if (_showArchive) ...[
              const SizedBox(height: 10),
              ScrollFx(child: AdsReviewArchiveStatusFilters(state: state, l10n: l10n, archiveStatus: _archiveStatus, selectArchiveStatus: _selectArchiveStatus)),
            ],
            const SizedBox(height: 14),
            ScrollFx(child: Row(
              children: [
                Expanded(
                  child: Text(
                    _showArchive
                        ? l10n.adsArchiveTitle
                        : l10n.productReviewListTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                AdsReviewCountBadge(label: state.reviews
                      .where((review) =>
                          !review.isPromoted &&
                          (review.status != ProductReviewStatus.pending) ==
                          _showArchive)
                      .length
                      .toString(), background: AppColors.infoBorder, foreground: AppColors.ink),
              ],
            )),
            const SizedBox(height: 10),
            if (!state.visibleReviews.any(_isShown))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42),
                child: Text(
                  _showArchive
                      ? (isArabic
                          ? 'لا توجد منتجات في الأرشيف.'
                          : 'No archived products.')
                      : l10n.productEmptyResults,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            for (final product in state.visibleReviews.where(_isShown))
              AdsReviewProductCard(product: product, order: state.visibleReviews.indexOf(product) + 1, isArabic: isArabic, l10n: l10n, openDetails: _openDetails, iconFor: _iconFor, categoryLabel: _categoryLabel, performAction: _performAction, restoreProduct: _restoreProduct, hostContext: context),
            if (_moreStatuses(context).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      final cubit = context.read<ProductReviewCubit>();
                      for (final status in _moreStatuses(context)) {
                        await cubit.loadMore(status);
                      }
                    },
                    icon: const MotionIcon(Icons.expand_more, size: 18),
                    label: Text(isArabic ? 'تحميل المزيد' : 'Load more'),
                  ),
                ),
              ),
          ],
        ),
        );
      },
    );
  }

  /// The review tab shows pending items only; the archive shows the rest by the
  /// status filter.
  bool _isShown(ProductReview review) {
    // Featured and VIP ads are managed only from the products promotion tab.
    if (review.isPromoted) return false;
    final archived = review.status != ProductReviewStatus.pending;
    if (archived != _showArchive) return false;
    return !_showArchive ||
        _archiveStatus == null ||
        review.status == _archiveStatus;
  }

  void _selectArchiveStatus(ProductReviewStatus? status) =>
      setState(() => _archiveStatus = status);

  int _pendingCategoryIdCount(ProductReviewLoaded state, int? categoryId) {
    return state.reviews
        .where(
          (review) =>
              !review.isPromoted &&
              review.status == ProductReviewStatus.pending &&
              (categoryId == null || review.categoryId == categoryId),
        )
        .length;
  }

  int _pendingCategoryCount(
    ProductReviewLoaded state,
    ProductCategory? category,
  ) {
    return state.reviews
        .where(
          (review) =>
              !review.isPromoted &&
              review.status == ProductReviewStatus.pending &&
              (category == null || review.category == category),
        )
        .length;
  }

  /// Statuses in the current view that have older ads on the server.
  List<ProductReviewStatus> _moreStatuses(BuildContext context) {
    final cubit = context.read<ProductReviewCubit>();
    final statuses = !_showArchive
        ? const [ProductReviewStatus.pending]
        : _archiveStatus != null
            ? [_archiveStatus!]
            : const [
                ProductReviewStatus.approved,
                ProductReviewStatus.rejected,
                ProductReviewStatus.suspended,
              ];
    return statuses.where(cubit.hasMore).toList();
  }

  Future<bool> _performAction(
    BuildContext context,
    ProductReview product,
    ProductReviewStatus status,
    AppLocalizations l10n, {
    bool saveDetails = false,
  }) async {
    final decision = await ProductReviewDialogs.requestDecision(
      context,
      product: product,
      status: status,
    );
    if (decision == null || !context.mounted) return false;

    final cubit = context.read<ProductReviewCubit>();
    if (saveDetails) {
      final detailsSaved = await cubit.updateDetails(product);
      if (!detailsSaved || !context.mounted) {
        if (context.mounted) {
          AppSnackBar.showError(context, cubit.lastError ?? l10n.productReviewUpdateError);
        }
        return false;
      }
    }
    final statusUpdated = await cubit.updateStatus(
      id: product.id,
      status: decision.status,
      decisionNote: decision.note,
      merchantNotificationRequested: decision.notifyMerchant,
    );
    if (!context.mounted) return false;
    if (!statusUpdated) {
      AppSnackBar.showError(context, cubit.lastError ?? l10n.productReviewUpdateError);
      return false;
    }
    AppSnackBar.showSuccess(context, l10n.productReviewActionSuccess);
    return true;
  }

  Future<void> _restoreProduct(
    BuildContext context,
    ProductReview product,
    AppLocalizations l10n,
  ) async {
    final reviewCubit = context.read<ProductReviewCubit>();
    final restored = await reviewCubit.updateStatus(
          id: product.id,
          status: ProductReviewStatus.pending,
        );
    if (!context.mounted) return;
    if (restored) {
      AppSnackBar.showSuccess(
        context,
        l10n.localeName.startsWith('ar')
            ? 'أعيد المنتج إلى قائمة المراجعة'
            : 'Product returned to the review queue',
      );
    } else {
      AppSnackBar.showError(context, reviewCubit.lastError ?? l10n.productReviewUpdateError);
    }
  }

  Future<void> _openDetails(
    BuildContext context,
    ProductReview product,
    bool isArabic,
    AppLocalizations l10n,
  ) {
    final navigator = Navigator.of(context);
    final parentRoute = ModalRoute.of(context);
    final cubit = context.read<ProductReviewCubit>();
    Future<void> submitDecision(
      ProductReview editedProduct,
      ProductReviewStatus status, {
      bool saveDetails = false,
    }) async {
      final updated = await _performAction(
        context,
        editedProduct,
        status,
        l10n,
        saveDetails: saveDetails,
      );
      if (!updated || !context.mounted) return;
      if (parentRoute != null) {
        navigator.popUntil((route) => route == parentRoute);
      }
    }

    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProductReviewDetailsScreen(
          product: product,
          isArabic: isArabic,
          loadFullDetails: () => cubit.loadDetails(product.id),
          onSubmit: (editedProduct, status) => submitDecision(
            editedProduct,
            status,
            saveDetails: true,
          ),
          onRequestEdit: (reason) async {
            final ok = await cubit.requestEdit(product.id, reason);
            if (!context.mounted) return ok;
            if (ok) {
              AppSnackBar.showSuccess(context,
                  isArabic ? 'اتبعت طلب التعديل للمعلن' : 'Edit request sent');
            } else {
              AppSnackBar.showError(
                  context, cubit.lastError ?? l10n.productReviewUpdateError);
            }
            return ok;
          },
        ),
      ),
    );
  }

  String _categoryLabel(ProductCategory category, AppLocalizations l10n) =>
      switch (category) {
        ProductCategory.homeAppliances => l10n.productCategoryHome,
        ProductCategory.electronics => l10n.productCategoryElectronics,
        ProductCategory.perfumesAndWatches => l10n.productCategoryWatches,
      };

  IconData _iconFor(ProductImageKind kind) => switch (kind) {
        ProductImageKind.watch => Icons.watch_outlined,
        ProductImageKind.appliance => Icons.kitchen_outlined,
        ProductImageKind.camera => Icons.camera_alt_outlined,
        ProductImageKind.phone => Icons.phone_iphone,
        ProductImageKind.fragrance => Icons.spa_outlined,
        ProductImageKind.tool => Icons.handyman_outlined,
      };
}
