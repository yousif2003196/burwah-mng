import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/my_finance_decisions_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaint_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaints_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/used_orders_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/escalations_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchase_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchases_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart';

/// الحساب الموحد ممكن يكون معاه أي دور من الاتنين (أو الاتنين مع بعض).
bool get isProductsSupervisor =>
    AuthSession.backendRole == 'SupervisorForAd' || AuthSession.backendRole == 'SupervisorUsed';

/// الشاشة اللي الإشعار بيفتحها، بغض النظر عن أي دور من الاتنين في التوكن.
/// null = إشعار للعلم بس.
Widget? productsNoticeTarget(BuildContext context, ProductsNotice notice) {
  final id = notice.refId ?? 0;
  final promotions = tr(context, 'الترويج', 'Promotions');
  Widget complaint(String type) => id > 0
      ? ComplaintDetailsScreen(type: type, id: id)
      : ProductsPage(title: tr(context, 'الشكاوى', 'Complaints'), body: const ComplaintsTab());
  return switch (notice.baseType) {
    'ad_review' ||
    'tm_redirected' ||
    'tm_decision_overridden' ||
    'tm_decision_confirmed' =>
      id > 0 ? AdDetailsScreen(adId: id) : null,
    'used_order' => UsedOrdersScreen(focusOrderId: notice.refId),
    'deal_review' => id > 0
        ? DealReviewDetailsScreen(orderId: id, canSupervise: true, canFinance: false)
        : const DealReviewScreen(),
    'promotion_offer' => ProductsPage(title: promotions, body: PromotionsTab(focusOfferId: notice.refId)),
    'vip_ad_deletion' =>
      ProductsPage(title: promotions, body: PromotionsTab(initialDeletions: true, focusAdId: notice.refId)),
    'wasalny_request' || 'wasalny_request_new' => id > 0
        ? PurchaseDetailsScreen(requestId: id)
        : ProductsPage(title: tr(context, 'طلبات الشراء', 'Purchase requests'), body: const PurchasesTab()),
    'support_ticket' || 'used_complaint' || 'used_complaint_escalation' => complaint('ticket'),
    'auction_mismatch' => complaint('auction'),
    'escalation_decision' || 'escalation_reply' || 'escalation_forwarded' => ProductsEscalationsScreen(focusId: notice.refId),
    'scope_request_decided' => ScopeExpansionScreen(focusId: notice.refId),
    'finance_request_done' || 'finance_request_rejected' => MyFinanceDecisionsScreen(focusId: notice.refId),
    _ => null,
  };
}

class ProductsNotificationsScreen extends StatefulWidget {
  const ProductsNotificationsScreen({super.key});

  @override
  State<ProductsNotificationsScreen> createState() => _ProductsNotificationsScreenState();
}

class _ProductsNotificationsScreenState extends State<ProductsNotificationsScreen> {
  final _api = sl<ProductsUnifiedApi>();
  late final _cubit = RemoteCubit<NoticePage>(_api.notices);
  late final StreamSubscription<RealtimeNotification> _live;

  /// آخر مشاهدة قبل فتح الشاشة: اللي أحدث منها مش مقروء.
  DateTime? _seenBefore;

  /// اللي اتفتح من الشاشة دي.
  final Set<ProductsNotice> _opened = {};
  final List<ProductsNotice> _older = [];
  String? _olderCursor;
  bool _loadingMore = false;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _live = RealtimeHub.instance.notifications.listen((_) => _refresh());
    _start();
  }

  @override
  void dispose() {
    _live.cancel();
    _cubit.close();
    super.dispose();
  }

  Future<void> _start() async {
    _seenBefore = await RealtimeHub.instance.lastSeen();
    await _refresh();
  }

  Future<void> _refresh() async {
    await RealtimeHub.instance.markAllSeen();
    if (!mounted) return;
    _older.clear();
    _olderCursor = null;
    _opened.clear();
    await _cubit.load();
  }

  String? _cursor(NoticePage page) => _older.isEmpty ? page.nextCursor : _olderCursor;

  Future<void> _loadMore(String cursor) async {
    setState(() => _loadingMore = true);
    final result = await _api.notices(cursor: cursor);
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      result.fold((failure) => showProductsMessage(context, failure.message, ok: false), (page) {
        _older.addAll(page.items);
        _olderCursor = page.nextCursor;
      });
    });
  }

  bool _unread(ProductsNotice n) {
    final seen = _seenBefore;
    final at = n.createdAt;
    return seen != null && at != null && at.isAfter(seen) && !_opened.contains(n);
  }

  bool _matches(ProductsNotice n) => switch (_filter) {
        'all' => true,
        'unread' => _unread(n),
        _ => n.group == _filter,
      };

  void _open(ProductsNotice notice) {
    setState(() => _opened.add(notice));
    final target = productsNoticeTarget(context, notice);
    if (target != null) {
      pushPage<void>(context, target);
      return;
    }
    showOpsSheet<void>(
      context,
      (sheet) => OpsSheetBody(
        title: notice.title,
        actions: [
          ProductAction(
            label: tr(context, 'تمام', 'OK'),
            solid: true,
            height: 46,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ],
        children: [
          SelectableText(notice.message, style: TextStyle(height: 1.7, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text('${dateOf(notice.createdAt)} ${timeOf(notice.createdAt)}', style: cardMetaStyle),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RemoteCubit<NoticePage>, RemoteState<NoticePage>>(
        bloc: _cubit,
        builder: (context, _) {
          final items = [...?_cubit.data?.items, ..._older];
          final unread = items.where(_unread).length;
          final filters = {
            'all': tr(context, 'الكل', 'All'),
            'unread': tr(context, 'مش مقروءة', 'Unread'),
            'ads': tr(context, 'إعلانات', 'Ads'),
            'promotions': tr(context, 'ترويج', 'Promotions'),
            'complaints': tr(context, 'شكاوى', 'Complaints'),
          };
          return ProductsPage(
            title: tr(context, 'الإشعارات', 'Notifications'),
            subtitle: unread == 0 ? null : tr(context, '$unread مش مقروءة', '$unread unread'),
            body: OpsRemoteList<NoticePage>(
              cubit: _cubit,
              padding: kProductsPagePadding,
              header: [
                OpsChips(chips: [
                  for (final f in filters.entries)
                    OpsChipData(
                      f.value,
                      selected: _filter == f.key,
                      count: f.key == 'unread' ? unread : null,
                      onTap: () => setState(() => _filter = f.key),
                    ),
                ]),
              ],
              builder: (context, page) {
                final rows = items.where(_matches).toList();
                final cursor = _cursor(page);
                return [
                  if (rows.isEmpty)
                    OpsEmpty(
                      icon: Icons.notifications_none_outlined,
                      text: tr(context, 'مفيش إشعارات هنا', 'No notifications here'),
                    ),
                  for (final n in rows) _NoticeTile(notice: n, unread: _unread(n), onTap: () => _open(n)),
                  if (cursor != null)
                    OpsButton(
                      kind: OpsButtonKind.outline,
                      label: tr(context, 'عرض المزيد', 'Show more'),
                      busy: _loadingMore,
                      onPressed: () => _loadMore(cursor),
                    ),
                ];
              },
            ),
          );
        },
      );
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice, required this.unread, required this.onTap});
  final ProductsNotice notice;
  final bool unread;
  final VoidCallback onTap;

  IconData get _icon => switch (notice.group) {
        'ads' => Icons.inventory_2_outlined,
        'promotions' => Icons.workspace_premium_outlined,
        'complaints' => Icons.support_agent,
        _ => switch (notice.baseType) {
            'wasalny_request' || 'wasalny_request_new' => Icons.handshake_outlined,
            'escalation_decision' || 'escalation_reply' || 'escalation_forwarded' => Icons.trending_up,
            'finance_request_done' || 'finance_request_rejected' => Icons.payments_outlined,
            'scope_request_decided' => Icons.add_location_alt_outlined,
            _ => Icons.notifications_none_outlined,
          },
      };

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: unread ? AppColors.surface : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.cardBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_icon, size: 22, color: unread ? AppColors.infoDark : faintText),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notice.title,
                          style: cardTitleStyle.copyWith(fontWeight: unread ? FontWeight.w800 : FontWeight.w600),
                        ),
                        Text(notice.message, maxLines: 3, overflow: TextOverflow.ellipsis, style: cardMetaStyle),
                        Text(
                          ago(context, notice.createdAt),
                          style: TextStyle(fontSize: 11, color: faintText),
                        ),
                      ],
                    ),
                  ),
                  if (unread)
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsetsDirectional.only(start: 8, top: 6),
                      decoration: BoxDecoration(color: AppColors.info, shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}
