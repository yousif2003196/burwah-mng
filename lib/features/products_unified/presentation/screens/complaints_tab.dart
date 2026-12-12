import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaint_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/complaint_actions.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// الشكاوى كلها في مكان واحد: شكاوى العملاء، نزاعات بيع المستعمل، وبلاغات المزادات.
class ComplaintsTab extends StatefulWidget {
  const ComplaintsTab({super.key});

  @override
  State<ComplaintsTab> createState() => _ComplaintsTabState();
}

class _ComplaintsTabState extends State<ComplaintsTab> with AutomaticKeepAliveClientMixin {
  final _api = sl<ProductsUnifiedApi>();
  late final _cubit = PagedCubit<ComplaintsPage>(_loader())..load();
  ConditionFilter _condition = ConditionFilter.all;
  String _state = 'new';

  /// '' = كل الأنواع.
  String _kind = '';

  static const _states = ['new', 'follow_up', 'waiting_customer', 'late', 'escalated', 'resolved'];

  /// أسماء الأعداد في رد السيرفر.
  static const _countKeys = {
    'new': 'needsDecision',
    'follow_up': 'followUp',
    'waiting_customer': 'waitingCustomer',
  };

  @override
  bool get wantKeepAlive => true;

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

  PageLoader<ComplaintsPage> _loader() {
    final (condition, state, kind) = (_condition, _state, _kind);
    return (page) => _api.complaints(condition: condition, state: state, kind: kind, page: page);
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.filter(_loader());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<RemoteCubit<ComplaintsPage>, RemoteState<ComplaintsPage>>(
      bloc: _cubit,
      builder: (context, _) => OpsRemoteList<ComplaintsPage>(
        cubit: _cubit,
        header: _header(_cubit.data),
        builder: (context, page) => [
          if (page.items.isEmpty)
            OpsEmpty(icon: Icons.support_agent, text: tr(context, 'مفيش شكاوى هنا', 'No complaints here')),
          for (final c in page.items) _ComplaintCard(complaint: c),
          LoadMoreButton(loaded: page.loaded, total: page.total, onLoad: _cubit.loadMore),
        ],
      ),
    );
  }

  List<Widget> _header(ComplaintsPage? page) {
    Widget counter(String kind, String label) => ProductsStatTile(
          dark: _kind == kind,
          value: page == null ? '—' : '${page.kinds[kind] ?? 0}',
          label: label,
          onTap: () => _apply(() => _kind = _kind == kind ? '' : kind),
        );
    return [
      ProductsStatsRow(tiles: [
        counter('customer', tr(context, 'شكاوى عملاء', 'Customer complaints')),
        counter('dispute', tr(context, 'نزاعات بيع', 'Sale disputes')),
        counter('auction', tr(context, 'بلاغات مزادات', 'Auction reports')),
      ]),
      ConditionFilterBar(
        value: _condition,
        counts: page?.conditions,
        onChanged: (c) => _apply(() => _condition = c),
      ),
      OpsChips(chips: [
        for (final s in _states)
          OpsChipData(
            complaintStateStyle(context, s).label,
            selected: _state == s,
            count: page?.states[_countKeys[s] ?? s],
            onTap: () => _apply(() => _state = s),
          ),
      ]),
    ];
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.complaint});
  final ProductComplaint complaint;

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final kind = complaintKindStyle(context, c.kind);
    final state = complaintStateStyle(context, c.state);
    void open() => pushPage<void>(context, ComplaintDetailsScreen(type: c.type, id: c.id));
    return OpsCard(
      padding: const EdgeInsets.all(12),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTopLine(
            badges: [
              ConditionBadge(used: c.used),
              OpsBadge(kind.label, tone: kind.tone, icon: kind.icon),
              OpsBadge(state.label, tone: state.tone),
              if (c.late) OpsBadge(tr(context, 'متأخرة', 'Late'), tone: OpsTone.danger),
            ],
            trailing: ago(context, c.createdAt),
          ),
          const SizedBox(height: 8),
          Text(
            c.title.isEmpty ? c.itemTitle : c.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: cardTitleStyle,
          ),
          if (c.description.isNotEmpty)
            Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardMetaStyle),
          const SizedBox(height: 4),
          Text(
            [
              c.number,
              if (c.itemTitle.isNotEmpty && c.title.isNotEmpty) c.itemTitle,
              if (c.buyer.name.isNotEmpty) tr(context, 'المشتري: ${c.buyer.name}', 'Buyer: ${c.buyer.name}'),
              if (c.seller.name.isNotEmpty) tr(context, 'البائع: ${c.seller.name}', 'Seller: ${c.seller.name}'),
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: cardMetaStyle,
          ),
          if (c.actionable) ...[
            const SizedBox(height: 10),
            OpsButtonRow(children: [
              ProductAction(label: tr(context, 'فتح ومتابعة', 'Open'), solid: true, onPressed: open),
              ProductAction(
                label: tr(context, 'تم الحل', 'Solved'),
                tone: OpsTone.success,
                onPressed: () => resolveComplaint(context, c),
              ),
              if (context.can(Permission.escalate))
                ProductAction(
                  label: tr(context, 'تصعيد', 'Escalate'),
                  tone: OpsTone.warning,
                  onPressed: () => escalateComplaint(context, c),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}
