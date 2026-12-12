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
import 'package:barwah_app/features/products_unified/presentation/widgets/ad_decisions.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/product_ad_card.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// الإعلانات اللي اتاخد فيها قرار، مع سبب القرار وإعادة للمراجعة.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final _api = sl<ProductsUnifiedApi>();
  late final _cubit = PagedCubit<AdsPage>(_loader())..load();
  ConditionFilter _condition = ConditionFilter.all;
  String _status = 'archive';

  static const _statuses = ['archive', 'approved', 'rejected', 'suspended', 'edit'];

  @override
  void initState() {
    super.initState();
    productsRevision.addListener(_cubit.load);
  }

  @override
  void dispose() {
    productsRevision.removeListener(_cubit.load);
    _cubit.close();
    super.dispose();
  }

  PageLoader<AdsPage> _loader() {
    final (condition, status) = (_condition, _status);
    return (page) => _api.ads(condition: condition, status: status, page: page);
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.filter(_loader());
  }

  int? _count(Map<String, int>? counts, String status) {
    if (counts == null) return null;
    if (status != 'archive') return counts[status];
    return _statuses.skip(1).fold<int>(0, (sum, s) => sum + (counts[s] ?? 0));
  }

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'الأرشيف', 'Archive'),
        subtitle: tr(context, 'الإعلانات اللي اتاخد فيها قرار', 'Ads with a decision'),
        body: BlocBuilder<RemoteCubit<AdsPage>, RemoteState<AdsPage>>(
          bloc: _cubit,
          builder: (context, _) {
            final page = _cubit.data;
            return OpsRemoteList<AdsPage>(
              cubit: _cubit,
              padding: kProductsPagePadding,
              header: [
                ConditionFilterBar(
                  value: _condition,
                  counts: page?.conditions,
                  onChanged: (c) => _apply(() => _condition = c),
                ),
                OpsChips(chips: [
                  for (final s in _statuses)
                    OpsChipData(
                      s == 'archive' ? tr(context, 'الكل', 'All') : adStatusStyle(context, s).label,
                      selected: _status == s,
                      count: _count(page?.statuses, s),
                      onTap: () => _apply(() => _status = s),
                    ),
                ]),
              ],
              builder: (context, page) => [
                if (page.items.isEmpty) OpsEmpty(text: tr(context, 'مفيش إعلانات هنا', 'No ads here')),
                for (final ad in page.items)
                  ProductAdCard(
                    ad: ad,
                    showStatus: true,
                    onTap: () => pushPage<void>(context, AdDetailsScreen(adId: ad.id)),
                    footer: AdCardActions(ad: ad),
                  ),
                LoadMoreButton(loaded: page.loaded, total: page.total, onLoad: _cubit.loadMore),
              ],
            );
          },
        ),
      );
}
