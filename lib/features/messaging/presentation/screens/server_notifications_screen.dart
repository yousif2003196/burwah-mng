import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/features/admin/presentation/screens/admin/admin_cash_blocked_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart' show tr;
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_escalations_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/assign_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applicant_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applications_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_profile_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/custody_deposit_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_approvals_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/my_finance_decisions_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/payouts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/wallet_topups_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/delivery_disputes_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/escalation_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_settlements_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/used_orders_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_orders_monitor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_decisions_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_complaints_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_merchants_without_manager_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_name_change_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_requests_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_product_promotions_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_complaints_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_location_requests_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_store_name_requests_screen.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_requests_inbox_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_server_escalations_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_orders_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_registration_review_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/supervised_merchants_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_gate_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/vip_ad_deletion_requests_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/ad_quick_review_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/auction_mismatch_reports_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_complaints_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_complaints_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_requests_review_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_providers_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_add_requests_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_request_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_rides_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_escalations_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/provider_applications_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_complaints_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_merchants_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisors_screen.dart';
import 'package:barwah_app/features/unassigned_reviews/presentation/screens/unassigned_reviews_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_complaints_cubit.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_complaints_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_promoted_ad_review_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_requests_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_request_details_screen.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_ops_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/decisions/admin_server_escalations_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_request_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/boss_operation.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaint_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/escalations_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';

class _ServerNotice {
  const _ServerNotice({
    required this.title,
    required this.message,
    required this.type,
    required this.refId,
    required this.createdAt,
  });

  final String title;
  final String message;
  final String type;
  final int? refId;
  final DateTime createdAt;

  factory _ServerNotice.fromJson(Map<String, dynamic> j) => _ServerNotice(
        title: '${j['title'] ?? ''}',
        message: '${j['message'] ?? ''}',
        type: '${j['type'] ?? 'other'}',
        refId: (j['refId'] as num?)?.toInt(),
        createdAt: RealtimeHub.parseServerDate(j['createdAt']) ?? DateTime.now(),
      );
}

/// The supervisor's real server notifications. Tapping one opens the matching
/// screen.
class ServerNotificationsScreen extends StatefulWidget {
  const ServerNotificationsScreen({super.key, required this.title, this.openNotice});

  final String title;

  /// إشعار الموبايل اللي المشرف داس عليه والتطبيق مقفول: بيتفتح على طول
  /// بنفس الشاشة اللي بتفتح لو داس عليه من القائمة.
  final ({String title, String message, String type, int? refId})? openNotice;

  @override
  State<ServerNotificationsScreen> createState() =>
      _ServerNotificationsScreenState();
}

class _ServerNotificationsScreenState extends State<ServerNotificationsScreen> {
  static const _pageSize = 30;

  List<_ServerNotice> _items = const [];
  bool _loading = true;
  bool _failed = false;
  bool _loadingMore = false;
  String? _nextCursor;
  int _requestId = 0;

  /// آخر مشاهدة قبل فتح الشاشة: اللي أحدث منها يتعلّم "جديد".
  DateTime? _seenBefore;
  StreamSubscription<dynamic>? _live;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _init();
    final push = widget.openNotice;
    if (push != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _open(_ServerNotice(
          title: push.title,
          message: push.message,
          type: push.type.isEmpty ? 'other' : push.type,
          refId: push.refId,
          createdAt: DateTime.now(),
        ));
      });
    }
    _live = RealtimeHub.instance.notifications.listen((_) {
      RealtimeHub.instance.markAllSeen();
      _load();
    });
  }

  Future<void> _init() async {
    _seenBefore = await RealtimeHub.instance.lastSeen();
    await RealtimeHub.instance.markAllSeen();
    await _load();
  }

  @override
  void dispose() {
    _live?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_nextCursor == null || _loadingMore || _loading) return;
    if (_scroll.position.extentAfter < 300) _loadMore();
  }

  /// السيرفر بيدعم cursor + limit؛ لو الرد فيه cursor للصفحة الجاية بنكمل منه.
  Future<(List<_ServerNotice>, String?)> _fetch({String? cursor}) async {
    final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(
      'api/Notification/HistoryOfNotification',
      queryParameters: {
        'limit': _pageSize,
        if (cursor != null) 'cursor': cursor,
      },
    );
    final body = response.data;
    var data = body is Map ? body['data'] : body;
    Object? next = body is Map ? (body['nextCursor'] ?? body['cursor']) : null;
    if (data is Map) {
      next ??= data['nextCursor'] ?? data['cursor'];
      data = data['items'] ?? data['data'];
    }
    if (data is! List) throw const FormatException('bad notifications');
    final items = [
      for (final j in data)
        if (j is Map<String, dynamic>) _ServerNotice.fromJson(j),
    ];
    final nextText = '${next ?? ''}'.trim();
    final hasMore = items.length >= _pageSize &&
        nextText.isNotEmpty &&
        nextText != 'null' &&
        nextText != cursor;
    return (items, hasMore ? nextText : null);
  }

  Future<void> _load() async {
    final req = ++_requestId;
    try {
      final (items, next) = await _fetch();
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!mounted || req != _requestId) return;
      setState(() {
        _items = items;
        _nextCursor = next;
        _loading = false;
        _failed = false;
      });
    } on Object catch (error) {
      debugPrint('Server notifications failed: $error');
      if (!mounted || req != _requestId) return;
      setState(() {
        _loading = false;
        _failed = _items.isEmpty;
      });
      if (_items.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث الإشعارات')),
        );
      }
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null) return;
    final req = _requestId;
    setState(() => _loadingMore = true);
    try {
      final (more, next) = await _fetch(cursor: cursor);
      if (!mounted || req != _requestId) return;
      setState(() {
        _items = [..._items, ...more];
        _nextCursor = next;
        _loadingMore = false;
      });
    } on Object catch (error) {
      debugPrint('Server notifications more failed: $error');
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _nextCursor = null;
      });
    }
  }

  bool _isNew(_ServerNotice n) {
    final seen = _seenBefore;
    return seen != null && n.createdAt.isAfter(seen);
  }

  IconData _iconFor(String type) => switch (_baseType(type)) {
        'merchant_pending' => Icons.how_to_reg_outlined,
        'merchant_order_late' => Icons.alarm_rounded,
        'merchant_withdrawal' => Icons.account_balance_wallet_outlined,
        'product_review' || 'ad_review' => Icons.inventory_2_outlined,
        'product_promotion' => Icons.workspace_premium_outlined,
        'auction_mismatch' => Icons.gavel_outlined,
        'escalation_decision' => Icons.gavel_outlined,
        'support_ticket' => Icons.support_agent_outlined,
        'merchant_unassigned' => Icons.person_add_alt_outlined,
        'unassigned_review' => Icons.assignment_late_outlined,
        'review_assignment_ended' => Icons.assignment_return_outlined,
        'wasalny_request_new' => Icons.handshake_outlined,
        'name_change' => Icons.badge_outlined,
        'merchant_location_change' => Icons.edit_location_alt_outlined,
        'merchant_store_name_change' => Icons.drive_file_rename_outline_rounded,
        'scope_request' || 'scope_request_decided' => Icons.add_location_alt_outlined,
        'tm_directive' || 'tm_broadcast' => Icons.campaign_outlined,
        'tm_decision_overridden' || 'tm_decision_confirmed' => Icons.rule_outlined,
        'tm_redirected' => Icons.alt_route_outlined,
        'tm_summon' => Icons.record_voice_over_outlined,
        'tm_supervisor_action' => Icons.fact_check_outlined,
        'tm_supervisors_assigned' || 'supervisor_manager_changed' => Icons.group_add_outlined,
        'tm_supervisor_boss_action' => Icons.admin_panel_settings_outlined,
        'tm_merchants_unassigned' || 'tm_merchants_moved' => Icons.storefront_outlined,
        'complaint_against_supervisor' => Icons.report_gmailerrorred_outlined,
        'supervisor_escalation' => Icons.trending_up,
        'stale_courier_order' => Icons.hourglass_bottom_rounded,
        'cod_approval' => Icons.payments_outlined,
        'courier_application' => Icons.two_wheeler_outlined,
        'courier_cash' => Icons.payments_outlined,
        'platform_wallet' => Icons.account_balance_outlined,
        'finance_withdrawal_new' => Icons.account_balance_wallet_outlined,
        'finance_topup_new' || 'wallet_topup' => Icons.add_card_outlined,
        'wallet_withdrawal' => Icons.account_balance_wallet_outlined,
        'finance_approval' || 'finance_request_done' || 'finance_request_rejected' => Icons.verified_outlined,
        'courier_assignment' || 'boss_order_ping' => Icons.local_shipping_outlined,
        'head_escalation' || 'provider_escalation' => Icons.trending_up,
        'boss_ad_decision' => Icons.campaign_outlined,
        'boss_order_report' => Icons.assignment_late_outlined,
        'boss_complaint' => Icons.report_gmailerrorred_outlined,
        'boss_pending_summary' => Icons.pending_actions_outlined,
        'boss_cash_blocked' => Icons.money_off_outlined,
        'supervisor_deletion_request' => Icons.person_remove_outlined,
        'merchant_assigned' => Icons.storefront_outlined,
        'promotion_offer' => Icons.local_offer_outlined,
        'head_broadcast' || 'head_directive' || 'admin_broadcast' => Icons.campaign_outlined,
        'head_warning' || 'head_explanation' || 'head_summon' || 'head_investigation' => Icons.report_outlined,
        _ => Icons.notifications_none_outlined,
      };

  String _age(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'الآن';
    if (d.inMinutes < 60) return 'منذ ${d.inMinutes} دقيقة';
    if (d.inHours < 24) return 'منذ ${d.inHours} ساعة';
    return 'منذ ${d.inDays} يوم';
  }

  /// Wasalny supervisor: complaints and head-of-supervisors decisions open the
  /// complaints; Wasalny requests open the request.
  Widget? _wasalnyTarget(_ServerNotice n) {
    Widget complaints(String filter, {int? ticket, int? escalation}) => BlocProvider(
          create: (_) => sl<WasalnyComplaintsCubit>()..loadComplaints(),
          child: WasalnyComplaintsScreen(
            embedded: true,
            initialFilter: filter,
            focusTicketId: ticket,
            focusEscalationId: escalation,
          ),
        );
    switch (n.type) {
      case 'vip_ad_deletion':
        return VipAdDeletionRequestsScreen(focusAdId: n.refId);
      case 'escalation_decision':
      case 'escalation_reply':
      case 'escalation_forwarded':
        return complaints('mine', escalation: n.refId);
      case 'support_ticket':
      case 'used_complaint':
      case 'used_complaint_escalation':
        return complaints('follow', ticket: n.refId);
      // إعلان مستعمل جديد أو معدّل محتاج مراجعة: يفتح الإعلان نفسه.
      case 'ad_review':
        final adId = n.refId;
        return adId != null && adId > 0 ? WasalnyPromotedAdReviewScreen(adId: '$adId') : null;
      // العميل رد على عرض مدة وسعر الباقة: طلب الترويج نفسه بيتفتح.
      case 'promotion_offer':
        return _promotionsTarget(n);
      case 'wasalny_request':
      // طلب وصلني جديد (أو اتسند له من مدير الحركة لأن منطقته مفيهاش مشرف).
      case 'wasalny_request_new':
        final id = n.refId;
        return id != null && id > 0
            ? WasalnyRequestDetailsScreen(requestId: id)
            : const WasalnyRequestsScreen();
      default:
        return null;
    }
  }

  /// Traffic manager: his supervisors' decisions open their activity, new
  /// supervisors open the supervisors tab, complaints and escalations open
  /// the complaints tab.
  Widget? _trafficTarget(_ServerNotice n) {
    switch (n.type) {
      case 'tm_supervisor_action':
        final id = n.refId;
        return TmActivityScreen(supervisorId: id != null && id > 0 ? id : null);
      // مشرف جديد في فريقه، أو المدير التنفيذي عمل إجراء على مشرف لسه معاه: صفحة المشرف نفسه.
      // المشرف اللي اتنقل من عنده أو اتحذف مبقاش يفتح، فبيفتح قايمة المشرفين.
      case 'tm_supervisors_assigned':
      case 'tm_supervisor_boss_action':
        final id = n.refId;
        final gone = n.title.contains('من عندك') || n.title.contains('حذفت');
        return id != null && id > 0 && !gone ? TmSupervisorDetailScreen(supervisorId: id) : const TmSupervisorsScreen();
      // تاجر من غير مشرف (جديد، أو منتج محتاج مراجعة، أو اتسلّم/اتنقل له): توزيع التجار.
      case 'merchant_unassigned':
      case 'tm_merchants_unassigned':
      case 'tm_merchants_moved':
        return TmMerchantsScreen(focusId: n.refId);
      case 'complaint_against_supervisor':
      case 'support_ticket':
        return TmComplaintsScreen(focusId: n.refId);
      case 'supervisor_escalation':
        return TmComplaintsScreen(focusEscalation: true, focusId: n.refId);
      // قرار المدير التنفيذي أو الأدمن على تصعيد هو رفعه: صفحة التصعيد بخط سيره.
      case 'escalation_decision':
        final id = n.refId;
        return id != null && id > 0 ? EscalationDetailsScreen(id: id) : const TmComplaintsScreen(focusEscalation: true);
      // نزاع توصيل عليه الدور (بعد 24 ساعة عند مشرف المناديب).
      case 'delivery_dispute_turn':
        return DeliveryDisputesScreen(asManager: true, focusOrderId: n.refId);
      // المدير التنفيذي ألغى قرار من قراراته.
      case 'tm_decision_reversed':
        return TmDecisionsScreen(initialStatus: 'mine', focusItemId: n.refId);
      default:
        return null;
    }
  }

  /// Couriers supervisor: a new join request opens the applicant, a courier
  /// who wants to hand in cash opens his profile (collect from there).
  Widget? _couriersTarget(_ServerNotice n) {
    if (n.type == 'delivery_dispute_turn') return DeliveryDisputesScreen(focusOrderId: n.refId);
    // المندوب اعتذر/مردّش على الإسناد، أو المدير التنفيذي بينبّه على طلب: شاشة إسناد الطلبات والطلب ده أولها.
    if (n.type == 'courier_assignment' || n.type == 'boss_order_ping') return AssignScreen(focusOrderId: n.refId);
    // المالية أكّدت أو رفضت إيداع العهدة.
    if (n.type == 'custody_deposit') return CustodyDepositScreen(focusId: n.refId);
    final id = n.refId;
    if (id == null || id <= 0) return null;
    return switch (n.type) {
      'courier_application' => CourierApplicantScreen(id: id),
      'courier_cash' => CourierProfileScreen(id: id),
      _ => null,
    };
  }

  /// المشرف المالي: حركة في محفظة التطبيق بتفتح المحفظة، وطلب سحب/شحن جديد بيفتح طابوره.
  Widget? _financeTarget(_ServerNotice n) => switch (n.type) {
        'platform_wallet' => const PlatformWalletScreen(),
        'finance_withdrawal_new' => PayoutsScreen(type: 'withdrawals', focusId: n.refId),
        'finance_topup_new' => WalletTopUpsScreen(focusId: n.refId),
        'finance_request' || 'delivery_dispute_finance' => PayoutsScreen(type: 'decisions', focusId: n.refId),
        'custody_deposit' => CustodyDepositsScreen(focusId: n.refId),
        // طلب مستني موافقة المالية (مرتبات، نسب، ...) أو اتاخد فيه قرار.
        'finance_gate' => n.refId != null ? FinanceGateDetailScreen(id: n.refId!) : const FinanceGateScreen(box: 'fs_mine'),
        // طلب شحن/سحب من مستخدم (بيوصل للمالية والأدمن).
        'wallet_topup' => WalletTopUpsScreen(focusId: n.refId),
        'wallet_withdrawal' => PayoutsScreen(type: 'withdrawals', focusId: n.refId),
        // الأدمن وافق أو رفض حاجة كانت مستنية توقيعه.
        'finance_approval' => FinanceApprovalsScreen(mine: true, focusId: n.refId),
        _ => null,
      };

  /// النوع من غير القسم: مدير الحركة بيبعت «tm_redirected.merchant_products» مثلًا.
  static String _baseType(String type) => type.split('.').first;

  /// What the traffic manager sent a supervisor about one of their items
  /// (redirected to them, or their decision confirmed or changed) opens the
  /// item; a reply or decision on their escalation opens their escalations.
  Widget? _managerNoticeTarget(_ServerNotice n) {
    final parts = n.type.split('.');
    final base = parts.first;
    final kind = parts.length > 1 ? parts[1] : null;
    final role = AuthSession.backendRole;
    final id = n.refId;
    const itemTypes = {'tm_redirected', 'tm_decision_overridden', 'tm_decision_confirmed'};
    if (itemTypes.contains(base)) {
      switch (role) {
        case 'SupervisorForAd':
          return id != null && id > 0 ? AdQuickReviewScreen(adId: id) : null;
        case 'SupervisorUsed':
          return id != null && id > 0 ? WasalnyPromotedAdReviewScreen(adId: '$id') : null;
        case 'SupervisorForServices':
          return ServicesRequestsReviewScreen(focusId: id);
        case 'SupervisorForMerchant':
          if (kind == 'promotions') return MerchantProductPromotionsScreen(focusId: id);
          if (kind == 'merchant_products') {
            return id != null && id > 0 ? MerchantProductDetailsScreen(id: id) : const AdsManagementScreen();
          }
          return MerchantRegistrationReviewScreen(focusId: id);
      }
      return null;
    }
    const escalationTypes = {'escalation_decision', 'escalation_reply', 'escalation_forwarded'};
    if (escalationTypes.contains(base)) {
      switch (role) {
        case 'SupervisorForAd':
          return ProductsEscalationsScreen(focusId: id);
        case 'SupervisorForServices':
        case 'SupervisorForWasalny':
          return ServicesEscalationsScreen(focusRef: _servicesRefOf(n));
        case 'SupervisorForMerchant':
          return MerchantServerEscalationsScreen(focusId: id);
        // مشرف المستعمل ومشرف المناديب ملهمش شاشة تصعيدات لوحدها: صفحة التصعيد نفسه.
        case 'SupervisorUsed':
        case 'SupervisorForDelivery':
          return id != null && id > 0 ? EscalationDetailsScreen(id: id) : null;
      }
    }
    return null;
  }

  /// الأدمن: شكوى/تصعيد أو طلب حذف مشرف مستني قراره بيفتح غرفة القرارات،
  /// وموافقات المالية وطلبات الشحن والسحب بتفتح طوابيرها.
  Widget? _adminTarget(_ServerNotice n) => switch (n.type) {
        // تصعيد مشرف وصل للأدمن (رقمه في الإشعار): صفحة التصعيد نفسه بقرارها.
        // شكوى ضد مشرف (CMP-SUP) أو طلب حذف مشرف: غرفة القرارات.
        'head_escalation' when (n.refId ?? 0) > 0 && !n.message.contains('CMP-SUP-') =>
          AdminEscalationDetailsScreen(id: n.refId!, api: AdminOpsApi(sl<OpsApi>())),
        'head_escalation' || 'supervisor_deletion_request' => const AdminEscalationsScreen(),
        'finance_approval' => FinanceApprovalsScreen(focusId: n.refId),
        'wallet_topup' => WalletTopUpsScreen(focusId: n.refId),
        'wallet_withdrawal' => PayoutsScreen(type: 'withdrawals', focusId: n.refId),
        _ => null,
      };

  /// The item number ("SRV-12", "TCK-5", "PRV-3") a services escalation
  /// notification names, so the escalation about it opens.
  static String? _servicesRefOf(_ServerNotice n) =>
      RegExp(r'(?:SRV|TCK|PRV)-(\d+)').firstMatch('${n.title} ${n.message}')?.group(1);

  /// Promotion offers: the promotions page with the offer's request open.
  Widget _promotionsTarget(_ServerNotice n) => ProductsPage(
        title: tr(context, 'الترويج', 'Promotions'),
        body: PromotionsTab(focusOfferId: n.refId),
      );

  Widget? _targetFor(_ServerNotice n) {
    // طلب مندوب اتسلّم بصورة ومستني مراجعة (مشرف المناديب) أو تأكيد مالي (المدير المالي).
    if (n.type == 'courier_review') {
      final role = AuthSession.backendRole;
      final id = n.refId;
      final finance = role == 'Accountant';
      final admin = role == 'Admin';
      return id != null && id > 0
          ? CourierOrderReviewDetailsScreen(orderId: id, canSupervise: !finance, canFinance: finance || admin)
          : CourierOrderReviewScreen(canSupervise: !finance, canFinance: finance || admin);
    }
    // طلب فيه منتجات مستعملة مستني موافقة مشرف المستعمل.
    if (n.type == 'used_order') return UsedOrdersScreen(focusOrderId: n.refId);
    // بيع بين مستخدمين: مراجعة الصور (مشرف المنتجات) أو إيداع مستحقات البائع (المدير المالي).
    if (n.type == 'deal_review') {
      final role = AuthSession.backendRole;
      final id = n.refId;
      final finance = role == 'Accountant';
      final admin = role == 'Admin';
      return id != null && id > 0
          ? DealReviewDetailsScreen(orderId: id, canSupervise: !finance, canFinance: finance || admin)
          : DealReviewScreen(canSupervise: !finance, canFinance: finance || admin);
    }
    // إعلان/طلب في منطقة مفيهاش مشرف من قسمه: مدير الحركة والمدير التنفيذي يسندوه أو يراجعوه.
    if (n.type == 'unassigned_review') return UnassignedReviewsScreen(focusId: n.refId);
    // تاجر طالب يغيّر مكان/عنوان محله: مشرفه (أو مدير الحركة/المدير التنفيذي لو ملوش مشرف) يوافق أو يرفض.
    if (n.type == 'merchant_location_change') return MerchantLocationRequestsScreen(focusId: n.refId);
    // تاجر طالب يغيّر اسم متجره: مشرفه (أو مدير الحركة/المدير التنفيذي لو ملوش مشرف) يوافق أو يرفض.
    if (n.type == 'merchant_store_name_change') return MerchantStoreNameRequestsScreen(focusId: n.refId);
    // مشرف طالب مدن زيادة (للمدير)، أو اتاخد قرار في طلبه (للمشرف).
    if (n.type == 'scope_request') return ScopeRequestsInboxScreen(focusId: n.refId);
    if (n.type == 'scope_request_decided') return ScopeExpansionScreen(focusId: n.refId);
    // طلب وصلني / مشوار مطار وصل لمشرف وصلني (أو إشعار قديم من رحلات المطار): تفاصيله وزرار الإلغاء.
    if (n.type == 'ride_review' || n.type == 'airport_trip') {
      final id = n.refId;
      return id != null && id > 0 ? WasalnyRideDetailsScreen(rideId: id) : const WasalnyRidesScreen();
    }
    // مدير حركة طالب مشرف جديد: المدير التنفيذي بينشئ الحساب أو يرفض.
    if (n.type == 'supervisor_add_request') return HeadAddRequestsScreen(focusId: n.refId);
    // المدير التنفيذي أنشأ المشرف أو رفض طلب الإضافة: طلبات مدير الحركة.
    if (n.type == 'tm_add_request_decided') return TmAddRequestScreen(focusId: n.refId);
    // طلب انضمام مقدم خدمة وصلني.
    if (n.type == 'wasalny_provider_application') {
      final id = n.refId;
      return id != null && id > 0 ? WasalnyProviderDetailsScreen(applicationId: id) : const WasalnyProvidersScreen();
    }
    // طلب عدّى عليه ساعتين من غير مندوب (أو اتصعّد لمدير الحركة/المدير التنفيذي): نفس الشاشة للكل.
    if (n.type == 'stale_courier_order') return StaleOrdersScreen(focusOrderId: n.refId);
    // طلب دفع عند الاستلام مستني موافقة مشرف المناديب (أو المدير التنفيذي لو المنطقة ملهاش مشرف).
    if (n.type == 'cod_approval') {
      final id = n.refId;
      return id != null && id > 0 ? CodOrderDetailsScreen(orderId: id) : const CodApprovalsScreen();
    }
    // طلب انضمام مندوب جديد وصل للمدير التنفيذي أو مدير الحركة (منطقته مفيهاش مشرف مناديب):
    // يفتح بيانات المندوب ومستنداته، ويقدر ياخد قراره من هناك.
    if (n.type == 'courier_application' &&
        (AuthSession.backendRole == 'BossOfSupervisor' || AuthSession.backendRole == 'SupervisorOfGovernorate')) {
      final id = n.refId;
      return id != null && id > 0 ? CourierApplicantScreen(id: id) : const CourierApplicationsScreen(asManager: true);
    }
    // تنبيهات المدير التنفيذي بكل اللي واقف عنده: إعلان اترفض/اتعلّق وبلاغ طلب ← «كل الطلبات»، وشكوى في صندوقه ← الشكاوى.
    if (AuthSession.backendRole == 'BossOfSupervisor') {
      if (n.type == 'boss_ad_decision') {
        return HeadSupervisorRequestsScreen(focusType: BossOperationType.ad, focusId: n.refId);
      }
      if (n.type == 'boss_order_report') {
        return HeadSupervisorRequestsScreen(focusType: BossOperationType.report, focusId: n.refId);
      }
      if (n.type == 'boss_complaint') return HeadSupervisorComplaintsScreen(focusId: n.refId);
      if (n.type == 'boss_cash_blocked') return AdminCashBlockedScreen(focusId: n.refId);
    }
    final fromManager = _managerNoticeTarget(n);
    if (fromManager != null) return fromManager;
    if (AuthSession.backendRole == 'Admin') {
      final admin = _adminTarget(n);
      if (admin != null) return admin;
    }
    // المالية نفّذت أو رفضت قرار صرف طلبته: «قراراتي المالية».
    // (رفض رد تأمين رحلة مطار بيوصل لمشرفين الخدمات: يفتح رحلات المطار).
    if (n.type == 'finance_request_done' || n.type == 'finance_request_rejected') {
      // تسوية المدير التنفيذي اتنفذت أو اترفضت: طلبات التسوية.
      if (AuthSession.backendRole == 'BossOfSupervisor' && n.message.contains('تسوية')) {
        final id = n.refId;
        return id != null && id > 0 ? FinanceRequestDetailsScreen(id: id) : const HeadSettlementsScreen();
      }
      return MyFinanceDecisionsScreen(focusId: n.refId);
    }
    // تصعيد من مشرف ملوش مدير حركة، أو مزود خدمة محتاج قرار: طلبات المدير التنفيذي.
    if (AuthSession.backendRole == 'BossOfSupervisor' && n.type == 'supervisor_escalation') {
      return HeadSupervisorRequestsScreen(focusEscalationId: n.refId);
    }
    if (AuthSession.backendRole == 'BossOfSupervisor' && n.type == 'provider_escalation') {
      return const HeadSupervisorRequestsScreen();
    }
    // العميل وافق/رفض/رد بعرض مضاد على عرض الباقة: طلب الترويج نفسه.
    if (AuthSession.backendRole == 'SupervisorForAd' && n.type == 'promotion_offer') {
      return _promotionsTarget(n);
    }
    // تاجر اتوزع على مشرف التجار (مش مستني مراجعة): قائمة تجاره والتاجر ده أولها.
    if (AuthSession.backendRole == 'SupervisorForMerchant' && n.type == 'merchant_assigned') {
      return SupervisedMerchantsScreen(focusId: n.refId);
    }
    // طلب عدّى وقت التجهيز اللي التاجر حدده: طلبات التاجر نفسه (المتأخر عليه علامة حمرا).
    if (AuthSession.backendRole == 'SupervisorForMerchant' && n.type == 'merchant_order_late') {
      final id = n.refId;
      if (id == null || id <= 0) return null;
      final store = n.title.replaceFirst('طلب متأخر عند ', '').trim();
      return MerchantOrdersScreen(merchantId: id, merchantName: store);
    }
    if (AuthSession.backendRole == 'Accountant') return _financeTarget(n);
    if (AuthSession.backendRole == 'SupervisorUsed') return _wasalnyTarget(n);
    if (AuthSession.backendRole == 'SupervisorForDelivery') return _couriersTarget(n);
    if (AuthSession.backendRole == 'SupervisorOfGovernorate') return _trafficTarget(n);
    // A complaint against a supervisor who has no traffic manager lands with the executive manager.
    if (AuthSession.backendRole == 'BossOfSupervisor' && n.type == 'complaint_against_supervisor') {
      return HeadSupervisorComplaintsScreen(focusId: n.refId);
    }
    final isProduct = AuthSession.backendRole == 'SupervisorForAd';
    if ((AuthSession.backendRole == 'SupervisorForServices' || AuthSession.backendRole == 'SupervisorForWasalny') &&
        n.type == 'escalation_decision') {
      return ServicesEscalationsScreen(focusRef: _servicesRefOf(n));
    }
    if (AuthSession.backendRole == 'SupervisorForMerchant' && n.type == 'escalation_decision') {
      return MerchantServerEscalationsScreen(focusId: n.refId);
    }
    // نزاع توصيل طلع للمدير التنفيذي: النزاع نفسه في صفحة الطلبات.
    if (AuthSession.backendRole == 'BossOfSupervisor' && n.type == 'delivery_dispute_turn') {
      return HeadSupervisorRequestsScreen(focusType: BossOperationType.dispute, focusId: n.refId);
    }
    // تاجر في محافظة مفيهاش مدير حركة: المدير التنفيذي يسلّمه لمدير حركة.
    if (n.type == 'merchant_unassigned') {
      return HeadMerchantsWithoutManagerScreen(focusId: n.refId);
    }
    // A user asked for a new name: the executive manager decides on it.
    if (n.type == 'name_change') {
      return HeadSupervisorNameChangeScreen(focusId: n.refId);
    }
    // مشرف المنتجات: إعلان جديد بيفتح المراجعة السريعة للإعلان نفسه.
    if (isProduct && n.type == 'ad_review') {
      final id = n.refId;
      return id != null && id > 0 ? AdQuickReviewScreen(adId: id) : null;
    }
    // طلب تمويل منتج من تاجر (جديد أو اتعدّل): شاشة التمويل، والطلب متعلّم.
    if (n.type == 'product_promotion') {
      return MerchantProductPromotionsScreen(focusId: n.refId);
    }
    if (AuthSession.backendRole == 'SupervisorForMerchant' && n.type == 'product_review') {
      final id = n.refId;
      return id == null ? const AdsManagementScreen() : MerchantProductDetailsScreen(id: id);
    }
    switch (n.type) {
      case 'vip_ad_deletion':
        return VipAdDeletionRequestsScreen(focusAdId: n.refId);
      case 'provider_application':
        return ProviderApplicationsScreen(focusId: n.refId);
      case 'service_review':
        return ServicesRequestsReviewScreen(focusId: n.refId);
      case 'service_escalation':
        return const HeadSupervisorRequestsScreen();
      case 'merchant_pending':
        return MerchantRegistrationReviewScreen(focusId: n.refId);
      case 'finance_gate':
        final gate = n.refId;
        if (gate != null) return FinanceGateDetailScreen(id: gate);
        return FinanceGateScreen(box: AuthSession.backendRole == 'Admin' ? 'admin_inbox' : 'fs_mine');
      case 'support_ticket':
        final ticket = n.refId;
        if (AuthSession.backendRole == 'SupervisorForMerchant') {
          return MerchantComplaintsScreen(focusId: ticket);
        }
        if (isProduct) {
          return ticket != null && ticket > 0
              ? ComplaintDetailsScreen(type: 'ticket', id: ticket)
              : const ProductSupervisorComplaintsScreen();
        }
        return ServicesComplaintsScreen(focusId: ticket);
      default:
        return null;
    }
  }

  void _open(_ServerNotice n) {
    if (n.type == 'auction_mismatch') {
      // The reports screen has its own app bar.
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AuctionMismatchReportsScreen(openAuctionId: n.refId),
      ));
      return;
    }
    final target = _targetFor(n);
    if (target == null) {
      // إشعار للعلم بس (توجيه، تعميم، تغيير إعدادات...): مالوش شاشة، فنعرض نصه كامل.
      _showDetails(n);
      return;
    }
    if (target is WasalnyRequestDetailsScreen ||
        target is WasalnyPromotedAdReviewScreen ||
        target is PayoutsScreen ||
        target is WalletTopUpsScreen ||
        target is PlatformWalletScreen ||
        target is FinanceApprovalsScreen ||
        target is MyFinanceDecisionsScreen ||
        target is CustodyDepositScreen ||
        target is SupervisedMerchantsScreen ||
        target is FinanceGateScreen ||
        target is FinanceGateDetailScreen ||
        target is ServicesEscalationsScreen ||
        target is ProviderApplicationsScreen ||
        target is MerchantServerEscalationsScreen ||
        target is MerchantProductDetailsScreen ||
        target is MerchantProductPromotionsScreen ||
        target is CustodyDepositsScreen ||
        target is AdQuickReviewScreen ||
        target is MerchantComplaintsScreen ||
        target is HeadSupervisorNameChangeScreen ||
        target is TmActivityScreen ||
        target is CourierApplicantScreen ||
        target is CourierProfileScreen ||
        target is DeliveryDisputesScreen ||
        target is CourierOrderReviewScreen ||
        target is CourierOrderReviewDetailsScreen ||
        target is DealReviewScreen ||
        target is DealReviewDetailsScreen ||
        target is TmDecisionsScreen ||
        target is TmMerchantsScreen ||
        target is HeadMerchantsWithoutManagerScreen ||
        target is UnassignedReviewsScreen ||
        target is WasalnyRideDetailsScreen ||
        target is HeadAddRequestsScreen ||
        target is TmAddRequestScreen ||
        target is WasalnyProviderDetailsScreen ||
        target is HeadOrdersMonitorScreen ||
        target is AdminCashBlockedScreen ||
        target is ProductsPage ||
        target is ProductsEscalationsScreen ||
        target is ComplaintDetailsScreen ||
        target is AdminEscalationDetailsScreen ||
        target is FinanceRequestDetailsScreen ||
        target is TmSupervisorDetailScreen ||
        target is VipAdDeletionRequestsScreen ||
        target is ServicesEscalationsScreen ||
        target is MerchantRegistrationReviewScreen) {
      // شاشة الطلب ليها شريطها العلوي.
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => target));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          title: Text(n.title),
        ),
        body: target,
      ),
    ));
  }

  void _showDetails(_ServerNotice n) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(_iconFor(n.type), size: 24, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(n.message, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 12),
              Text(
                '${_age(n.createdAt)} · ${ar ? 'إشعار للعلم، مفيش إجراء مطلوب من هنا' : 'For your information, no action here'}',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(ar ? 'تمام' : 'OK'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyOrFailed() => Padding(
        padding: const EdgeInsets.only(top: 120),
        child: Column(
          children: [
            Icon(
              _failed ? Icons.cloud_off_outlined : Icons.notifications_off_outlined,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(_failed ? 'تعذر تحميل الإشعارات' : 'لا توجد إشعارات'),
            if (_failed) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      );

  /// Notices the traffic manager sends to a supervisor (HANDOFF 5.2.5, 5.2.6).
  /// (`tm_supervisor_action` and `tm_supervisors_assigned` go *to* the
  /// traffic manager, so they are not labelled as coming from him.)
  static const _toTrafficManager = {
    'tm_supervisor_action',
    'tm_supervisors_assigned',
    'tm_supervisor_boss_action',
    'tm_merchants_unassigned',
    'tm_merchants_moved',
    'tm_decision_reversed',
  };

  bool _fromTrafficManager(String type) =>
      type.startsWith('tm_') && !_toTrafficManager.contains(_baseType(type));

  String _trafficLabel(String type) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return switch (_baseType(type)) {
      'tm_scope_changed' => ar ? 'مدير الحركة عدّل نطاقك' : 'The traffic manager changed your area',
      'tm_supervisor_suspended' => ar ? 'إيقاف من مدير الحركة' : 'Suspended by the traffic manager',
      'tm_supervisor_reactivated' => ar ? 'تفعيل من مدير الحركة' : 'Reactivated by the traffic manager',
      'tm_broadcast' => ar ? 'رسالة من مدير الحركة' : 'Message from the traffic manager',
      'tm_decision_overridden' => ar ? 'مدير الحركة عدّل قرارك' : 'The traffic manager changed your decision',
      'tm_decision_confirmed' => ar ? 'مدير الحركة أكّد قرارك' : 'The traffic manager confirmed your decision',
      'tm_redirected' => ar ? 'اتوجّه لك من مدير الحركة' : 'Redirected to you by the traffic manager',
      'tm_summon' => ar ? 'استدعاء من مدير الحركة' : 'Summoned by the traffic manager',
      _ => ar ? 'توجيه من مدير الحركة' : 'Directive from the traffic manager',
    };
  }

  Widget _tile(_ServerNotice n) {
    final openable = _targetFor(n) != null || n.type == 'auction_mismatch';
    final fresh = _isNew(n);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      // كل إشعار بيتفتح: اللي ليه شاشة بيروحها، والباقي بيعرض نصه كامل.
      onTap: () => _open(n),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: fresh
              ? AppColors.primaryDark.withValues(alpha: 0.06)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: fresh
                ? AppColors.primaryDark.withValues(alpha: 0.35)
                : AppColors.cardBorder,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_iconFor(n.type), size: 22, color: AppColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_fromTrafficManager(n.type))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        _trafficLabel(n.type),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warningDark,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          n.title,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (fresh)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsetsDirectional.only(start: 6),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      if (openable)
                        const Icon(Icons.chevron_left, size: 20),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(n.message),
                  const SizedBox(height: 6),
                  Text(
                    _age(n.createdAt),
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          title: Text(widget.title),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : BrandRefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  itemCount: _items.isEmpty ? 1 : _items.length + 1,
                  itemBuilder: (context, i) {
                    if (_items.isEmpty) return _emptyOrFailed();
                    if (i == _items.length) {
                      return _loadingMore
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _tile(_items[i]),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
