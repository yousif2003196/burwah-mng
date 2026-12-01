import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion.dart';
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

class ProductAdsReviewScreen extends StatefulWidget {
  const ProductAdsReviewScreen({super.key});

  @override
  State<ProductAdsReviewScreen> createState() => _ProductAdsReviewScreenState();
}

class _ProductAdsReviewScreenState extends State<ProductAdsReviewScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchive = false;

  /// فلتر الحالة داخل الأرشيف (null = كل الحالات).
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
                    state.message ??
                        (state.failure == ProductReviewFailure.loading
                            ? l10n.productReviewLoadError
                            : l10n.productReviewUpdateError),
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
        // اللي ظاهر فعلًا بعد البحث والتصنيف والتبويب: منه العداد والترقيم.
        final shown = state.visibleReviews.where(_isShown).toList();

        return BrandRefreshIndicator(
          onRefresh: () => context.read<ProductReviewCubit>().refresh(),
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            ScrollFx(child: _buildSummary(state, l10n)),
            const SizedBox(height: 12),
            ScrollFx(child: _buildSearch(context, l10n)),
            const SizedBox(height: 10),
            ScrollFx(child: _buildCategoryFilters(context, state, l10n)),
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
              ScrollFx(child: _buildArchiveStatusFilters(state, l10n)),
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
                _countBadge(
                  '${shown.length}',
                  AppColors.infoBorder,
                  AppColors.ink,
                ),
              ],
            )),
            const SizedBox(height: 10),
            if (shown.isEmpty)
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
            for (var i = 0; i < shown.length; i++)
              _buildProductCard(
                context,
                shown[i],
                i + 1,
                isArabic,
                l10n,
              ),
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

  Widget _buildSummary(ProductReviewLoaded state, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        boxShadow: AppColors.blueGlow,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const MotionIcon(
                  Icons.shield_outlined,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.productSupervisorWelcome,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      l10n.productReviewSubtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.68),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              _smallTag(l10n.fieldSupervisorTag),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _summaryMetric(
                  count: state.approvedCount,
                  label: l10n.productApprovedAdsCount,
                  icon: Icons.verified_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryMetric(
                  count: state.pendingTotal ?? state.pendingCount,
                  label: l10n.productPendingAdsCount,
                  icon: Icons.pending_actions_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric({
    required int count,
    required String label,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          MotionIcon(icon, color: AppColors.infoBorder, size: 18),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountText(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.infoDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 9),
      ),
    );
  }

  Widget _buildSearch(BuildContext context, AppLocalizations l10n) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: context.read<ProductReviewCubit>().setSearchQuery,
        decoration: InputDecoration(
          hintText: l10n.productSearchHint,
          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 11),
          prefixIcon: MotionIcon(Icons.search, color: AppColors.textMuted),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.adsClearSearch,
                  onPressed: () {
                    _searchController.clear();
                    context.read<ProductReviewCubit>().setSearchQuery('');
                  },
                  icon: const MotionIcon(Icons.close, size: 18),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 13, 12, 12),
        ),
      ),
    );
  }

  /// تبويب المراجعة يعرض المعلّق فقط، والأرشيف يعرض الباقي حسب فلتر الحالة.
  bool _isShown(ProductReview review) {
    // الإعلانات المميزة وVIP تُدار من تبويب ترويج المنتجات فقط.
    if (review.isPromoted) return false;
    final archived = review.status != ProductReviewStatus.pending;
    if (archived != _showArchive) return false;
    return !_showArchive ||
        _archiveStatus == null ||
        review.status == _archiveStatus;
  }

  Widget _buildArchiveStatusFilters(
    ProductReviewLoaded state,
    AppLocalizations l10n,
  ) {
    final options = <({String label, ProductReviewStatus? status})>[
      (label: l10n.productCategoryAll, status: null),
      (label: l10n.productStatusApproved, status: ProductReviewStatus.approved),
      (label: l10n.productStatusRejected, status: ProductReviewStatus.rejected),
      (
        label: l10n.productStatusSuspended,
        status: ProductReviewStatus.suspended,
      ),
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
              selected: _archiveStatus == options[index].status,
              onSelected: (_) =>
                  setState(() => _archiveStatus = options[index].status),
              showCheckmark: false,
              selectedColor: AppColors.primaryDark,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(
                color: _archiveStatus == options[index].status
                    ? Colors.white
                    : AppColors.textSecondary,
                fontSize: 10,
              ),
              side: BorderSide(
                color: _archiveStatus == options[index].status
                    ? AppColors.ink
                    : AppColors.cardBorder,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryFilters(
    BuildContext context,
    ProductReviewLoaded state,
    AppLocalizations l10n,
  ) {
    if (state.categories.isNotEmpty) {
      // التصنيفات اللي فيها إعلانات في التبويب الحالي بس (والمختار يفضل ظاهر).
      final options = <({String label, int? id})>[
        (label: l10n.productCategoryAll, id: null),
        for (final category in state.categories)
          if (category.id == state.categoryIdFilter ||
              _pendingCategoryIdCount(state, category.id) > 0)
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
                  '${options[index].label} (${_pendingCategoryIdCount(state, options[index].id)})',
                ),
                selected: state.categoryIdFilter == options[index].id,
                onSelected: (_) => context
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
                '${categories[index].label} (${_pendingCategoryCount(state, categories[index].category)})',
              ),
              selected: state.categoryFilter == categories[index].category,
              onSelected: (_) => context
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

  Widget _buildProductCard(
    BuildContext context,
    ProductReview product,
    int order,
    bool isArabic,
    AppLocalizations l10n,
  ) {
    final isPending = product.status == ProductReviewStatus.pending;
    final title = isArabic ? product.titleAr : product.titleEn;
    final merchant = isArabic ? product.merchantNameAr : product.merchantNameEn;
    final price = isArabic ? product.priceAr : product.priceEn;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: AppColors.surfaceHighlight,
                child: CountText(
                  '$order',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                product.reference,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              MotionIcon(
                Icons.access_time,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                _receivedAgo(context, product.receivedMinutesAgo),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          if (product.editRequested) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.warningBorder),
              ),
              child: Text(
                isArabic
                    ? 'بانتظار تعديل المعلن${(product.decisionNote ?? '').isEmpty ? '' : ' — ${product.decisionNote!.replaceFirst('طلب تعديل: ', '')}'}'
                    : 'Waiting for the seller to edit',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: AppColors.warningDark, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _openDetails(context, product, isArabic, l10n),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 86,
                  height: 82,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    children: [
                      if (product.imageUrls.isNotEmpty)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              product.imageUrls.first,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: MotionIcon(
                                  _iconFor(product.imageKind),
                                  color: AppColors.ink,
                                  size: 38,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Center(
                          child: MotionIcon(
                            _iconFor(product.imageKind),
                            color: AppColors.ink,
                            size: 38,
                          ),
                        ),
                      PositionedDirectional(
                        end: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.blueFill,
                            border: AppColors.blueEdge,
                            boxShadow: AppColors.blueGlow,
                            color: AppColors.primaryDark,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l10n.adsImageCount(product.photoCount.toString()),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (product.isFeatured)
                          _featuredTag(l10n.productFeaturedBadge),
                        _categoryTag(
            product.categoryName ?? _categoryLabel(product.category, l10n)),
                        _categoryTag(
                          product.condition == ProductCondition.used
                              ? l10n.productConditionUsed
                              : l10n.productConditionNew,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!isPending &&
                        (product.decisionNote ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${isArabic ? 'السبب' : 'Reason'}: ${product.decisionNote}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: AppColors.primaryDark,
                          child: MotionIcon(
                            Icons.person,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            merchant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        CountText(
                          price,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => _openDetails(context, product, isArabic, l10n),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  MotionIcon(
                    Icons.touch_app_outlined,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      l10n.productReviewImagesHint,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ),
                  MotionIcon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 7.0;
                // قبول / إيقاف / رفض في صف واحد. "إخفاء" اتشال لأن السيرفر
                // معندوش حالة مخفي: hide/{id} بيوقف الإعلان (Suspended).
                final buttonWidth = (constraints.maxWidth - spacing * 2) / 3;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 7,
                  children: [
                    SizedBox(
                      width: buttonWidth,
                      child: _actionButton(
                        label: l10n.productAcceptAction,
                        icon: Icons.check_circle_outline,
                        background: AppColors.successDark,
                        foreground: Colors.white,
                        onPressed: () => _performAction(
                          context,
                          product,
                          ProductReviewStatus.approved,
                          l10n,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: buttonWidth,
                      child: _actionButton(
                        label: l10n.productSuspendAction,
                        icon: Icons.pause_circle_outline,
                        background: AppColors.warningBorder,
                        foreground: AppColors.warningDark,
                        onPressed: () => _performAction(
                          context,
                          product,
                          ProductReviewStatus.suspended,
                          l10n,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: buttonWidth,
                      child: _actionButton(
                        label: l10n.productRejectAction,
                        icon: Icons.cancel_outlined,
                        background: AppColors.dangerBorder,
                        foreground: AppColors.dangerDark,
                        onPressed: () => _performAction(
                          context,
                          product,
                          ProductReviewStatus.rejected,
                          l10n,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            const SizedBox(height: 7),
            Row(
              children: [
                _statusTag(product.status, l10n),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _restoreProduct(context, product, l10n),
                  icon: const MotionIcon(Icons.restart_alt, size: 17),
                  label: Text(isArabic ? 'إعادة للمراجعة' : 'Return to review'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _categoryTag(String label) {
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

  Widget _featuredTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.warningBorder,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(Icons.star, size: 11, color: AppColors.warningDark),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: AppColors.warningDark,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  /// عدد إعلانات التصنيف في التبويب الحالي (المعلّق، أو الأرشيف بفلتر حالته).
  int _pendingCategoryIdCount(ProductReviewLoaded state, int? categoryId) {
    return state.reviews
        .where(
          (review) =>
              _isShown(review) &&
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
              _isShown(review) &&
              (category == null || review.category == category),
        )
        .length;
  }

  /// الحالات اللي ليها إعلانات أقدم على السيرفر في العرض الحالي.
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

  Widget _statusTag(ProductReviewStatus status, AppLocalizations l10n) {
    final (label, color, background) = switch (status) {
      ProductReviewStatus.pending => (
          l10n.productPendingAdsCount,
          AppColors.info,
          AppColors.infoLight,
        ),
      ProductReviewStatus.approved => (
          l10n.productStatusApproved,
          AppColors.success,
          AppColors.successBorder,
        ),
      ProductReviewStatus.hidden => (
          l10n.productStatusHidden,
          AppColors.textSecondary,
          AppColors.surfaceLight,
        ),
      ProductReviewStatus.rejected => (
          l10n.productStatusRejected,
          AppColors.danger,
          AppColors.dangerBorder,
        ),
      ProductReviewStatus.suspended => (
          l10n.productStatusSuspended,
          AppColors.warningDark,
          AppColors.warningBorder,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _countBadge(String label, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color background,
    required Color foreground,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 42,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: MotionIcon(icon, size: 15),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
    );
  }

  Future<bool> _performAction(
    BuildContext context,
    ProductReview product,
    ProductReviewStatus status,
    AppLocalizations l10n,
  ) async {
    final decision = await ProductReviewDialogs.requestDecision(
      context,
      product: product,
      status: status,
    );
    if (decision == null || !context.mounted) return false;

    final cubit = context.read<ProductReviewCubit>();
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
    final isArabic = l10n.localeName.startsWith('ar');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isArabic ? 'إرجاع للمراجعة؟' : 'Return to review?'),
        content: Text(isArabic
            ? '"${product.titleAr}" هيرجع لقيد المراجعة وهتحتاج تاخد فيه قرار تاني.'
            : '"${product.titleEn}" will go back to the review queue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.productCancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isArabic ? 'إرجاع' : 'Return'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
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
      ProductReview product,
      ProductReviewStatus status,
    ) async {
      final updated = await _performAction(context, product, status, l10n);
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
          onSubmit: submitDecision,
          onSaveDetails: (edited) async {
            final ok = await cubit.updateDetails(edited);
            if (!context.mounted) return ok;
            if (ok) {
              AppSnackBar.showSuccess(
                  context, isArabic ? 'اتحفظ تعديل الإعلان' : 'Ad updated');
            } else {
              AppSnackBar.showError(
                  context, cubit.lastError ?? l10n.productReviewUpdateError);
            }
            return ok;
          },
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

/// "منذ دقيقة / ساعة / يوم" بدل عدد الدقائق دايمًا.
String _receivedAgo(BuildContext context, int minutes) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  if (minutes < 1) return arabic ? 'الآن' : 'Just now';
  if (minutes < 60) {
    if (!arabic) return minutes == 1 ? '1 minute ago' : '$minutes minutes ago';
    return switch (minutes) {
      1 => 'منذ دقيقة',
      2 => 'منذ دقيقتين',
      <= 10 => 'منذ $minutes دقائق',
      _ => 'منذ $minutes دقيقة',
    };
  }
  final hours = minutes ~/ 60;
  if (hours < 24) {
    if (!arabic) return hours == 1 ? '1 hour ago' : '$hours hours ago';
    return switch (hours) {
      1 => 'منذ ساعة',
      2 => 'منذ ساعتين',
      <= 10 => 'منذ $hours ساعات',
      _ => 'منذ $hours ساعة',
    };
  }
  final days = hours ~/ 24;
  if (!arabic) return days == 1 ? '1 day ago' : '$days days ago';
  return switch (days) {
    1 => 'منذ يوم',
    2 => 'منذ يومين',
    <= 10 => 'منذ $days أيام',
    _ => 'منذ $days يوم',
  };
}
