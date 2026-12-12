import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// سجل القرارات: كل قرار بترتيبه وسببه.
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final _api = sl<ProductsUnifiedApi>();
  late final _cubit = PagedCubit<AuditPage>(_loader())..load();
  ConditionFilter _condition = ConditionFilter.all;
  String _group = 'all';

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  PageLoader<AuditPage> _loader() {
    final (condition, group) = (_condition, _group);
    return (page) => _api.audit(condition: condition, group: group, page: page);
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.filter(_loader());
  }

  @override
  Widget build(BuildContext context) {
    final groups = {
      'all': tr(context, 'الكل', 'All'),
      'ads': tr(context, 'إعلانات', 'Ads'),
      'promotions': tr(context, 'ترويج', 'Promotions'),
      'purchases': tr(context, 'طلبات الشراء', 'Purchase requests'),
      'complaints': tr(context, 'شكاوى', 'Complaints'),
    };
    return ProductsPage(
      title: tr(context, 'سجل القرارات', 'Decision log'),
      subtitle: tr(context, 'كل قراراتك بالترتيب', 'All your decisions in order'),
      body: BlocBuilder<RemoteCubit<AuditPage>, RemoteState<AuditPage>>(
        bloc: _cubit,
        builder: (context, _) => OpsRemoteList<AuditPage>(
          cubit: _cubit,
          padding: kProductsPagePadding,
          header: [
            ConditionFilterBar(
              value: _condition,
              counts: _cubit.data?.conditions,
              onChanged: (c) => _apply(() => _condition = c),
            ),
            OpsChips(chips: [
              for (final g in groups.entries)
                OpsChipData(g.value, selected: _group == g.key, onTap: () => _apply(() => _group = g.key)),
            ]),
          ],
          builder: (context, page) => [
            if (page.items.isEmpty)
              OpsEmpty(icon: Icons.history, text: tr(context, 'مفيش قرارات هنا', 'No decisions here'))
            else
              OpsCard(child: AuditTimeline(items: page.items)),
            LoadMoreButton(loaded: page.loaded, total: page.total, onLoad: _cubit.loadMore),
          ],
        ),
      ),
    );
  }
}

class AuditTimeline extends StatelessWidget {
  const AuditTimeline({super.key, required this.items});
  final List<AuditItem> items;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < items.length; i++)
            TimelineRow(
              last: i == items.length - 1,
              color: switch (items[i].group) {
                'ads' => AppColors.info,
                'promotions' => AppColors.warning,
                'complaints' => AppColors.danger,
                'purchases' => AppColors.success,
                _ => AppColors.borderMedium,
              },
              child: _AuditEntry(item: items[i]),
            ),
        ],
      );
}

class _AuditEntry extends StatelessWidget {
  const _AuditEntry({required this.item});
  final AuditItem item;

  @override
  Widget build(BuildContext context) {
    final used = item.used;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(item.label, style: cardTitleStyle.copyWith(fontSize: 13)),
            if (used != null) ConditionBadge(used: used),
          ],
        ),
        Text(
          [item.refKey, item.title].where((s) => s.isNotEmpty).join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: cardMetaStyle,
        ),
        if (item.note.isNotEmpty)
          Text(item.note, style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.textPrimary)),
        Text('${dateOf(item.at)} ${timeOf(item.at)}', style: TextStyle(fontSize: 11, color: faintText)),
      ],
    );
  }
}
