import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products/data/datasources/product_promotion_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/promotions_cubit.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotion_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/decision_sheet.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/product_ad_card.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/promotion_actions.dart';

/// تاب الترويج: الطلبات (جديد ومستعمل) وطلبات حذف إعلانات VIP.
class PromotionsTab extends StatefulWidget {
  const PromotionsTab({super.key, this.initialDeletions = false, this.focusOfferId, this.focusAdId});

  /// يفتح على طلبات حذف VIP (من الإشعار).
  final bool initialDeletions;

  /// إشعار عرض سعر/مدة: طلب الترويج اللي عليه العرض ده بيتفتح على طول.
  final int? focusOfferId;

  /// إشعار طلب حذف VIP: طلب الإعلان ده بيطلع أول القايمة ومتعلّم.
  final int? focusAdId;

  @override
  State<PromotionsTab> createState() => _PromotionsTabState();
}

class _PromotionsTabState extends State<PromotionsTab> with AutomaticKeepAliveClientMixin {
  late final _cubit = PromotionsCubit(promotions: promotionsApi(), api: sl<ProductsUnifiedApi>())..load();
  ConditionFilter _condition = ConditionFilter.all;
  late final _offerFocus = NoticeFocus(widget.focusOfferId);

  /// null = طلبات حذف VIP.
  late PromotionStage? _stage = widget.initialDeletions ? null : PromotionStage.needsDecision;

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

  /// The request the offer notification is about: its stage is shown and its details open.
  void _openFocusedOffer(PromotionsData data) {
    _offerFocus.openOnce<ProductPromotionRequest>(
      context,
      data.requests,
      (r) => int.tryParse(r.offer?.id ?? ''),
      (r) {
        setState(() => _stage = stageOf(r));
        pushPage<void>(context, PromotionDetailsScreen(request: r));
      },
    );
  }

  List<ProductPromotionRequest> _inStage(PromotionsData data, PromotionStage stage) =>
      data.requests.where((r) => stageOf(r) == stage).toList();

  SplitCount? _conditionCounts(PromotionsData? data) {
    if (data == null) return null;
    final stage = _stage;
    return SplitCount.of(
        stage == null ? data.deletions.map((d) => d.used) : _inStage(data, stage).map((r) => r.used));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<RemoteCubit<PromotionsData>, RemoteState<PromotionsData>>(
      bloc: _cubit,
      builder: (context, _) => OpsRemoteList<PromotionsData>(
        cubit: _cubit,
        header: _header(_cubit.data),
        builder: (context, data) {
          _openFocusedOffer(data);
          return _stage == null ? _deletions(data) : _requests(data, _stage!);
        },
      ),
    );
  }

  List<Widget> _header(PromotionsData? data) {
    final waiting = data == null ? null : _inStage(data, PromotionStage.needsDecision);
    final active = data == null ? null : _inStage(data, PromotionStage.active);
    return [
      ProductsStatsRow(tiles: [
        ProductsStatTile(
          dark: true,
          value: waiting == null ? '—' : '${waiting.length}',
          label: tr(context, 'مستني قرارك', 'Your decision'),
          detail: waiting == null ? '' : splitText(context, SplitCount.of(waiting.map((r) => r.used))),
          onTap: () => setState(() => _stage = PromotionStage.needsDecision),
        ),
        ProductsStatTile(
          value: active == null ? '—' : '${active.length}',
          label: tr(context, 'ترويج نشط', 'Active'),
          detail: data == null || data.vipLimit == 0
              ? ''
              : tr(context, 'VIP: ${data.vipRunning} من ${data.vipLimit}', 'VIP: ${data.vipRunning} of ${data.vipLimit}'),
          onTap: () => setState(() => _stage = PromotionStage.active),
        ),
        ProductsStatTile(
          value: data == null ? '—' : '${data.deletions.length}',
          label: tr(context, 'طلبات حذف VIP', 'VIP deletions'),
          valueColor: (data?.deletions.isNotEmpty ?? false) ? AppColors.danger : null,
          onTap: () => setState(() => _stage = null),
        ),
      ]),
      ConditionFilterBar(
        value: _condition,
        counts: _conditionCounts(data),
        onChanged: (c) => setState(() => _condition = c),
      ),
      OpsChips(chips: [
        for (final stage in PromotionStage.values)
          OpsChipData(
            _stageLabel(stage),
            selected: _stage == stage,
            count: data == null ? null : _inStage(data, stage).length,
            onTap: () => setState(() => _stage = stage),
          ),
        OpsChipData(
          tr(context, 'حذف VIP', 'VIP deletion'),
          selected: _stage == null,
          count: data?.deletions.length,
          onTap: () => setState(() => _stage = null),
        ),
      ]),
    ];
  }

  String _stageLabel(PromotionStage stage) => switch (stage) {
        PromotionStage.needsDecision => tr(context, 'مستني قرارك', 'Your decision'),
        PromotionStage.negotiating => tr(context, 'في تفاوض', 'Negotiating'),
        PromotionStage.active => tr(context, 'نشط', 'Active'),
        PromotionStage.archive => tr(context, 'الأرشيف', 'Archive'),
      };

  List<Widget> _requests(PromotionsData data, PromotionStage stage) {
    final rows = _inStage(data, stage).where((r) => _condition.matches(r.used)).toList();
    return [
      if (stage == PromotionStage.active)
        for (final area in data.vipAreas) _VipCapacity(area: area),
      if (rows.isEmpty)
        OpsEmpty(icon: Icons.workspace_premium_outlined, text: tr(context, 'مفيش طلبات ترويج هنا', 'No promotions here')),
      for (final r in rows) _PromotionCard(request: r),
    ];
  }

  List<Widget> _deletions(PromotionsData data) {
    final rows = focusFirst(data.deletions.where((d) => _condition.matches(d.used)).toList(), widget.focusAdId, (d) => d.adId);
    return [
      if (rows.isEmpty)
        OpsEmpty(icon: Icons.delete_outline, text: tr(context, 'مفيش طلبات حذف', 'No deletion requests')),
      for (final d in rows) _DeletionCard(deletion: d, focused: widget.focusAdId != null && d.adId == widget.focusAdId),
    ];
  }
}

class _VipCapacity extends StatelessWidget {
  const _VipCapacity({required this.area});
  final VipGovernorateCount area;

  @override
  Widget build(BuildContext context) => OpsCard(
        padding: const EdgeInsets.all(12),
        child: VipCapacityBar(name: area.name, running: area.running, limit: area.limit, waiting: area.waiting),
      );
}

class _PromotionCard extends StatelessWidget {
  const _PromotionCard({required this.request});
  final ProductPromotionRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final offer = r.offer;
    void open() => pushPage<void>(context, PromotionDetailsScreen(request: r));
    return OpsCard(
      padding: const EdgeInsets.all(12),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(url: r.adImage, size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardTopLine(
                      badges: [
                        ConditionBadge(used: r.used),
                        PlanBadge(vip: r.isVip),
                        if (r.status != ProductPromotionStatus.pending) PromotionStatusBadge(request: r),
                        if (offer != null && offer.isPending && offer.fromUser)
                          OpsBadge(tr(context, 'البائع رد بعرض', 'Counter-offer'), tone: OpsTone.info),
                      ],
                      trailing: ago(context, r.requestedAt),
                    ),
                    const SizedBox(height: 5),
                    Text(r.productNameAr, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                    Text(
                      '${egp(context, r.amount)} · ${daysText(context, r.durationDays)}',
                      style: cardPriceStyle,
                    ),
                    Text(
                      [r.merchantNameAr, if ((r.paymentNote ?? '').isNotEmpty) r.paymentNote!, r.governorate ?? '']
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: cardMetaStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (r.status == ProductPromotionStatus.pending) ...[
            const SizedBox(height: 10),
            OpsButtonRow(children: [
              if (context.can(Permission.accept))
                ProductAction(
                  label: tr(context, 'اعتماد', 'Approve'),
                  solid: true,
                  onPressed: () => approvePromotion(context, r),
                ),
              ProductAction(label: tr(context, 'التفاصيل', 'Details'), onPressed: open),
              if (context.can(Permission.reject))
                ProductAction(
                  label: tr(context, 'رفض', 'Reject'),
                  tone: OpsTone.danger,
                  onPressed: () => rejectPromotion(context, r),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _DeletionCard extends StatelessWidget {
  const _DeletionCard({required this.deletion, this.focused = false});
  final VipDeletion deletion;
  final bool focused;

  String _money(BuildContext context) {
    final d = deletion;
    if (d.paid == null) return '';
    return tr(
      context,
      'دفع ${egp(context, d.paid!)} · استخدم ${d.daysUsed ?? 0} يوم · هيرجعله ${egp(context, d.refund ?? 0)}',
      'Paid ${egp(context, d.paid!)} · used ${d.daysUsed ?? 0} days · refund ${egp(context, d.refund ?? 0)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = deletion;
    final api = sl<ProductsUnifiedApi>();
    return OpsCard(
      focused: focused,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(url: d.imageUrl, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardTopLine(
                      badges: [ConditionBadge(used: d.used), const PlanBadge(vip: true)],
                      trailing: ago(context, d.createdAt),
                    ),
                    const SizedBox(height: 5),
                    Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                    Text(d.ownerName, style: cardMetaStyle),
                    if (_money(context).isNotEmpty) Text(_money(context), style: cardMetaStyle),
                  ],
                ),
              ),
            ],
          ),
          if (d.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            OpsNote('${tr(context, 'السبب', 'Reason')}: ${d.reason}', tone: OpsTone.neutral, margin: EdgeInsets.zero),
          ],
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            ProductAction(
              label: tr(context, 'موافقة وحذف', 'Approve and delete'),
              solid: true,
              onPressed: () => confirmProductsAction(
                context,
                title: tr(context, 'حذف الإعلان نهائي', 'Delete the ad'),
                message: tr(
                  context,
                  '«${d.title}» هيتحذف ومش هيرجع، ومكانه في الـ VIP هيفضى. ${(d.refund ?? 0) > 0 ? '${egp(context, d.refund!)} (الجزء الباقي من الباقة) هتتبعت للمالية عشان ترجع للبائع.' : ''}',
                  '"${d.title}" is deleted for good and its VIP place is freed. ${(d.refund ?? 0) > 0 ? 'Finance refunds ${egp(context, d.refund!)}.' : ''}',
                ),
                confirmLabel: tr(context, 'موافقة وحذف', 'Approve and delete'),
                danger: true,
                submit: () => api.approveDeletion(d.id),
              ),
            ),
            ProductAction(
              label: tr(context, 'رفض الطلب', 'Refuse'),
              tone: OpsTone.danger,
              onPressed: () => showDecisionSheet(
                context,
                subject: d.title,
                used: d.used,
                options: [
                  DecisionOption(
                    label: tr(context, 'رفض طلب الحذف', 'Refuse the deletion'),
                    confirmLabel: tr(context, 'تأكيد الرفض', 'Confirm'),
                    danger: true,
                    submit: (note) => api.rejectDeletion(d.id, note),
                  ),
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
