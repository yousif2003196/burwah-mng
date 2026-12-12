import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/purchase_actions.dart';

/// تفاصيل طلب الشراء: المنتج، الطرفين، وسجل القرارات.
class PurchaseDetailsScreen extends StatefulWidget {
  const PurchaseDetailsScreen({super.key, required this.requestId});

  final int requestId;

  @override
  State<PurchaseDetailsScreen> createState() => _PurchaseDetailsScreenState();
}

class _PurchaseDetailsScreenState extends State<PurchaseDetailsScreen> {
  late final _cubit = RemoteCubit<PurchaseDetails>(() => sl<ProductsUnifiedApi>().purchase(widget.requestId))..load();

  @override
  void initState() {
    super.initState();
    ReviewTimer.open('wasalny', widget.requestId);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _decide(Future<bool> Function() action) async {
    if (await action()) await _cubit.load();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<RemoteCubit<PurchaseDetails>, RemoteState<PurchaseDetails>>(
        bloc: _cubit,
        builder: (context, _) {
          final details = _cubit.data;
          return ProductsPage(
            title: tr(context, 'طلب شراء #REQ-${widget.requestId}', 'Request #REQ-${widget.requestId}'),
            subtitle: details == null ? null : ago(context, details.request.createdAt),
            bottom: details == null ? const [] : _actions(details.request),
            body: OpsRemoteList<PurchaseDetails>(
              cubit: _cubit,
              padding: kProductsPagePadding,
              builder: (context, d) => _content(context, d),
            ),
          );
        },
      );

  List<Widget> _content(BuildContext context, PurchaseDetails details) {
    final r = details.request;
    final status = purchaseStatusStyle(context, r.status);
    void chat(ProductPerson person, String role) => pushPage<void>(
          context,
          AdOwnerChatScreen(
            adId: r.adId,
            adTitle: person.name,
            subtitle: '#${r.number} · ${r.title}',
            requestId: r.id,
            withRole: role,
          ),
        );
    return [
      OpsCard(
        padding: const EdgeInsets.all(12),
        onTap: r.adId > 0 ? () => pushPage<void>(context, AdDetailsScreen(adId: r.adId)) : null,
        child: Row(
          children: [
            ProductThumb(url: r.imageUrl, size: 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    const ConditionBadge(used: true),
                    OpsBadge(status.label, tone: status.tone),
                  ]),
                  const SizedBox(height: 5),
                  Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                  Text(egp(context, r.price), style: cardPriceStyle),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: faintText),
          ],
        ),
      ),
      if (r.reason.isNotEmpty) OpsNote('${tr(context, 'السبب', 'Reason')}: ${r.reason}', tone: status.tone),
      if (r.buyerNote.isNotEmpty) OpsNote('${tr(context, 'ملاحظة المشتري', 'Buyer note')}: ${r.buyerNote}'),
      OpsSectionTitle(tr(context, 'الطرفين', 'Parties')),
      PartyCard(
        role: tr(context, 'المشتري', 'Buyer'),
        person: r.buyer,
        onChat: () => chat(r.buyer, 'buyer'),
      ),
      PartyCard(
        role: tr(context, 'البائع', 'Seller'),
        person: r.seller,
        onChat: () => chat(r.seller, 'seller'),
      ),
      const SizedBox(height: 6),
      OpsSectionTitle(tr(context, 'سجل القرارات', 'Decision log')),
      OpsCard(
        child: details.history.isEmpty
            ? Text(tr(context, 'لسه مفيش قرارات', 'No decisions yet'), style: cardMetaStyle)
            : DecisionTimeline(entries: details.history),
      ),
    ];
  }

  List<Widget> _actions(PurchaseRequest r) {
    if (!r.underReview) {
      return [
        ProductAction(
          label: tr(context, 'إعادة للمراجعة', 'Back to review'),
          icon: Icons.undo_rounded,
          height: 46,
          onPressed: () => _decide(() => reopenPurchase(context, r)),
        ),
      ];
    }
    return [
      if (context.can(Permission.accept))
        ProductAction(
          label: tr(context, 'اعتماد وفتح المحادثة', 'Approve and open the chat'),
          icon: Icons.check_circle_outline,
          solid: true,
          height: 48,
          onPressed: () => _decide(() => approvePurchase(context, r)),
        ),
      OpsButtonRow(children: [
        if (context.can(Permission.hold))
          ProductAction(
            label: tr(context, 'تجميد', 'Freeze'),
            tone: OpsTone.warning,
            height: 44,
            onPressed: () => _decide(() => freezePurchase(context, r)),
          ),
        if (context.can(Permission.escalate))
          ProductAction(
            label: tr(context, 'تصعيد', 'Escalate'),
            height: 44,
            onPressed: () => _decide(() => escalatePurchase(context, r)),
          ),
        if (context.can(Permission.reject))
          ProductAction(
            label: tr(context, 'رفض', 'Reject'),
            tone: OpsTone.danger,
            height: 44,
            onPressed: () => _decide(() => rejectPurchase(context, r)),
          ),
      ]),
    ];
  }
}
