import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/archive_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/ad_decisions.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/product_ad_card.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// تاب المراجعة: أرقام النهارده، بحث، فلتر جديد/مستعمل، والإعلانات اللي مستنية قرار.
class AdsReviewTab extends StatefulWidget {
  const AdsReviewTab({super.key, required this.stats});

  final RemoteCubit<ProductsStats> stats;

  @override
  State<AdsReviewTab> createState() => _AdsReviewTabState();
}

class _AdsReviewTabState extends State<AdsReviewTab> with AutomaticKeepAliveClientMixin {
  final _api = sl<ProductsUnifiedApi>();
  late final PagedCubit<AdsPage> _cubit = PagedCubit<AdsPage>(_loader())..load();
  ConditionFilter _condition = ConditionFilter.all;
  String _status = 'pending';
  String _search = '';
  NamedCount? _category;
  Timer? _debounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    productsRevision.addListener(_cubit.load);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    productsRevision.removeListener(_cubit.load);
    _cubit.close();
    super.dispose();
  }

  PageLoader<AdsPage> _loader() {
    final (condition, status, search, category) = (_condition, _status, _search, _category?.id);
    return (page) =>
        _api.ads(condition: condition, status: status, search: search, categoryId: category, page: page);
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.filter(_loader());
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _apply(() => _search = text);
    });
  }

  Future<void> _pickCategory(List<NamedCount> categories) async {
    final picked = await showOpsSheet<NamedCount>(
      context,
      (_) => _CategorySheet(categories: categories, selected: _category?.id),
    );
    if (picked == null || !mounted) return;
    _apply(() => _category = picked.id == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<RemoteCubit<AdsPage>, RemoteState<AdsPage>>(
      bloc: _cubit,
      builder: (context, _) => OpsRemoteList<AdsPage>(
        cubit: _cubit,
        header: _header(_cubit.data),
        builder: (context, page) => [
          if (page.items.isEmpty)
            OpsEmpty(
              icon: Icons.inventory_2_outlined,
              text: _search.isEmpty
                  ? tr(context, 'مفيش إعلانات مستنية هنا', 'Nothing waiting here')
                  : tr(context, 'مفيش نتايج للبحث', 'No results'),
            ),
          for (final ad in page.items)
            ProductAdCard(
              ad: ad,
              onTap: () => pushPage<void>(context, AdDetailsScreen(adId: ad.id)),
              footer: AdCardActions(ad: ad),
            ),
          LoadMoreButton(loaded: page.loaded, total: page.total, onLoad: _cubit.loadMore),
        ],
      ),
    );
  }

  List<Widget> _header(AdsPage? page) => [
        BlocBuilder<RemoteCubit<ProductsStats>, RemoteState<ProductsStats>>(
          bloc: widget.stats,
          builder: (context, _) => _StatsTiles(stats: widget.stats.data),
        ),
        OpsSearchField(
          hint: tr(context, 'ابحث برقم الإعلان أو اسم المنتج أو البائع', 'Search by ad number, product or seller'),
          onChanged: _onSearch,
        ),
        ConditionFilterBar(
          value: _condition,
          counts: page?.conditions,
          onChanged: (c) => _apply(() => _condition = c),
        ),
        OpsChips(chips: [
          OpsChipData(
            tr(context, 'قيد المراجعة', 'In review'),
            selected: _status == 'pending',
            count: page?.statuses['pending'],
            onTap: () => _apply(() => _status = 'pending'),
          ),
          OpsChipData(
            tr(context, 'مستني تعديل البائع', 'Waiting for edits'),
            selected: _status == 'edit',
            count: page?.statuses['edit'],
            onTap: () => _apply(() => _status = 'edit'),
          ),
          OpsChipData(
            tr(context, 'الأرشيف', 'Archive'),
            selected: false,
            onTap: () => pushPage<void>(context, const ArchiveScreen()),
          ),
          OpsChipData(
            '${_category?.name ?? tr(context, 'كل الأقسام', 'All categories')} ▾',
            selected: _category != null,
            onTap: () => _pickCategory(page?.categories ?? const []),
          ),
        ]),
      ];
}

class _StatsTiles extends StatelessWidget {
  const _StatsTiles({required this.stats});
  final ProductsStats? stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final rate = s?.approvalRateToday;
    return ProductsStatsRow(tiles: [
      ProductsStatTile(
        dark: true,
        value: s == null ? '—' : '${s.pending.all}',
        label: tr(context, 'مستني مراجعتك', 'Waiting for you'),
        detail: s == null ? '' : splitText(context, s.pending),
      ),
      ProductsStatTile(
        value: s == null ? '—' : '${s.approvedToday}',
        label: tr(context, 'اتعتمد النهارده', 'Approved today'),
        detail: rate == null ? '' : tr(context, 'نسبة القبول ${rate.round()}%', '${rate.round()}% accepted'),
      ),
      ProductsStatTile(
        value: s == null ? '—' : '${s.late}',
        valueColor: (s?.late ?? 0) > 0 ? toneColor(OpsTone.danger) : null,
        label: tr(context, 'متأخر +24 س', 'Late +24 h'),
        detail: (s?.late ?? 0) > 0 ? tr(context, 'راجعهم الأول', 'Review first') : '',
      ),
    ]);
  }
}

class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.categories, required this.selected});
  final List<NamedCount> categories;
  final int? selected;

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'القسم', 'Category'),
        children: [
          for (final c in [(id: 0, name: tr(context, 'كل الأقسام', 'All categories'), count: 0), ...categories])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.name, style: cardTitleStyle),
              trailing: (selected ?? 0) == c.id
                  ? const Icon(Icons.check_rounded)
                  : c.count > 0
                      ? Text('${c.count}', style: cardMetaStyle)
                      : null,
              onTap: () => Navigator.of(context).pop(c),
            ),
          const SizedBox(height: 12),
        ],
      );
}
