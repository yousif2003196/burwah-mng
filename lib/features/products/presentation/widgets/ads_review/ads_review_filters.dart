import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_cubit.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_state.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class AdsReviewArchiveStatusFilters extends StatelessWidget {
  const AdsReviewArchiveStatusFilters({super.key, 
    required this.state,
    required this.l10n,
    required this.archiveStatus,
    required this.selectArchiveStatus,
  });

  final ProductReviewLoaded state;
  final AppLocalizations l10n;
  final ProductReviewStatus? archiveStatus;
  final void Function(ProductReviewStatus?) selectArchiveStatus;

  @override
  Widget build(BuildContext context) {
    final options = <({String label, ProductReviewStatus? status})>[
      (label: l10n.productCategoryAll, status: null),
      (label: l10n.productStatusApproved, status: ProductReviewStatus.approved),
      (label: l10n.productStatusRejected, status: ProductReviewStatus.rejected),
      (
        label: l10n.productStatusSuspended,
        status: ProductReviewStatus.suspended,
      ),
      (label: l10n.productStatusHidden, status: ProductReviewStatus.hidden),
    ];
    int count(ProductReviewStatus? status) => state.visibleReviews
        .where((review) =>
            !review.isPromoted &&
            review.status != ProductReviewStatus.pending &&
            (status == null || review.status == status))
        .length;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < options.length; index++) ...[
            if (index > 0) const SizedBox(width: 7),
            ChoiceChip(
              label: Text(
                '${options[index].label} (${count(options[index].status)})',
              ),
              selected: archiveStatus == options[index].status,
              onSelected: (_) => selectArchiveStatus(options[index].status),
              showCheckmark: false,
              selectedColor: AppColors.primaryDark,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(
                color: archiveStatus == options[index].status
                    ? Colors.white
                    : AppColors.textSecondary,
                fontSize: 10,
              ),
              side: BorderSide(
                color: archiveStatus == options[index].status
                    ? AppColors.ink
                    : AppColors.cardBorder,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdsReviewCategoryFilters extends StatelessWidget {
  const AdsReviewCategoryFilters({super.key, 
    required this.state,
    required this.l10n,
    required this.pendingCategoryIdCount,
    required this.pendingCategoryCount,
    required this.hostContext,
  });

  final ProductReviewLoaded state;
  final AppLocalizations l10n;
  final int Function(ProductReviewLoaded, int?) pendingCategoryIdCount;
  final int Function(ProductReviewLoaded, ProductCategory?) pendingCategoryCount;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    if (state.categories.isNotEmpty) {
      final options = <({String label, int? id})>[
        (label: l10n.productCategoryAll, id: null),
        for (final category in state.categories)
          (label: category.name, id: category.id),
      ];
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var index = 0; index < options.length; index++) ...[
              if (index > 0) const SizedBox(width: 7),
              ChoiceChip(
                label: Text(
                  '${options[index].label} (${pendingCategoryIdCount(state, options[index].id)})',
                ),
                selected: state.categoryIdFilter == options[index].id,
                onSelected: (_) => hostContext
                    .read<ProductReviewCubit>()
                    .setCategoryIdFilter(options[index].id),
                showCheckmark: false,
                selectedColor: AppColors.primaryDark,
                backgroundColor: AppColors.surface,
                labelStyle: TextStyle(
                  color: state.categoryIdFilter == options[index].id
                      ? Colors.white
                      : AppColors.textSecondary,
                  fontSize: 10,
                ),
                side: BorderSide(
                  color: state.categoryIdFilter == options[index].id
                      ? AppColors.ink
                      : AppColors.cardBorder,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final categories = <({String label, ProductCategory? category})>[
      (label: l10n.productCategoryAll, category: null),
      (
        label: l10n.productCategoryHome,
        category: ProductCategory.homeAppliances,
      ),
      (
        label: l10n.productCategoryElectronics,
        category: ProductCategory.electronics,
      ),
      (
        label: l10n.productCategoryWatches,
        category: ProductCategory.perfumesAndWatches,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < categories.length; index++) ...[
            if (index > 0) const SizedBox(width: 7),
            ChoiceChip(
              label: Text(
                '${categories[index].label} (${pendingCategoryCount(state, categories[index].category)})',
              ),
              selected: state.categoryFilter == categories[index].category,
              onSelected: (_) => hostContext
                  .read<ProductReviewCubit>()
                  .setCategoryFilter(categories[index].category),
              showCheckmark: false,
              selectedColor: AppColors.primaryDark,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(
                color: state.categoryFilter == categories[index].category
                    ? Colors.white
                    : AppColors.textSecondary,
                fontSize: 10,
              ),
              side: BorderSide(
                color: state.categoryFilter == categories[index].category
                    ? AppColors.ink
                    : AppColors.cardBorder,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdsReviewSearchBar extends StatelessWidget {
  const AdsReviewSearchBar({super.key, 
    required this.l10n,
    required this.searchController,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final TextEditingController searchController;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: TextField(
        controller: searchController,
        onChanged: hostContext.read<ProductReviewCubit>().setSearchQuery,
        decoration: InputDecoration(
          hintText: l10n.productSearchHint,
          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 11),
          prefixIcon: MotionIcon(Icons.search, color: AppColors.textMuted),
          suffixIcon: searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.adsClearSearch,
                  onPressed: () {
                    searchController.clear();
                    hostContext.read<ProductReviewCubit>().setSearchQuery('');
                  },
                  icon: const MotionIcon(Icons.close, size: 18),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 13, 12, 12),
        ),
      ),
    );
  }
}

class AdsReviewCategoryTag extends StatelessWidget {
  const AdsReviewCategoryTag({super.key, 
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: AppColors.info, fontSize: 8),
      ),
    );
  }
}
