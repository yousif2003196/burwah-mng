import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/data/models/couriers_models.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applicant_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_supervisor_assign.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_merchants_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart' show TmKindInfo;
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/admin_review_reassign.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// One supervisor's work report: what waits for his decision now, and what he
/// approved / held / rejected / deleted in the chosen period, 50 a page.
/// A waiting courier opens the join request (view only).
class TmSupervisorWorkScreen extends StatefulWidget {
  const TmSupervisorWorkScreen({super.key, required this.supervisorId, this.name, this.initialStatus = 'pending'});

  final int supervisorId;
  final String? name;

  /// pending | approved | held | rejected | deleted.
  final String initialStatus;

  @override
  State<TmSupervisorWorkScreen> createState() => _TmSupervisorWorkScreenState();
}

class _TmSupervisorWorkScreenState extends State<TmSupervisorWorkScreen> {
  static const _dayOptions = [7, 30, 90];
  static const _statuses = ['pending', 'approved', 'held', 'rejected', 'deleted'];

  late String _status = widget.initialStatus;
  int _days = 30;
  String _search = '';
  Timer? _debounce;

  Json? _head;
  final _items = <Json>[];
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  int _request = 0;

  /// الأدمن: كل عنصر متعلّق ليه زرار «إسناد لمشرف تاني».
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    TmKindInfo.load().then((info) {
      if (mounted && info.isAdmin) setState(() => _admin = true);
    }, onError: (_) {});
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || !_hasMore)) return;
    final request = ++_request;
    if (reset) {
      _page = 1;
      _hasMore = true;
      _items.clear();
      _error = null;
    }
    setState(() => _loading = true);
    final result = await tmApi.supervisorWork(widget.supervisorId,
        status: _status, days: _days, page: _page, search: _search.isEmpty ? null : _search);
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (d) {
        _head = d;
        _items.addAll(d.objs('items'));
        _hasMore = d.flag('hasMore');
        _page++;
      });
    });
  }

  void _set({String? status, int? days}) {
    setState(() {
      if (status != null) _status = status;
      if (days != null) _days = days;
    });
    _load(reset: true);
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _search = value.trim();
      _load(reset: true);
    });
  }

  String _statusLabel(BuildContext context, String s) => switch (s) {
        'pending' => tr(context, 'متعلّق عنده', 'Waiting for him'),
        'approved' => tr(context, 'قبلها', 'Approved'),
        'held' => tr(context, 'علّقها', 'Held'),
        'rejected' => tr(context, 'رفضها', 'Rejected'),
        'deleted' => tr(context, 'حذفها', 'Deleted'),
        _ => s,
      };

  @override
  Widget build(BuildContext context) {
    final head = _head;
    final sup = head?.obj('supervisor') ?? const <String, dynamic>{};
    final counts = head?.obj('counts') ?? const <String, dynamic>{};
    final name = sup.str('name', widget.name ?? '');
    return OpsPage(
      title: name.isEmpty
          ? tr(context, 'تقرير شغل المشرف', 'Supervisor report')
          : tr(context, 'تقرير شغل $name', "$name's work report"),
      subtitle: sup.str('type').isEmpty ? null : tmTypeLabel(context, sup.str('type')),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _load();
          return false;
        },
        child: BrandRefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
            children: [
              if (head != null) ...[
                OpsStatsRow(tiles: [
                  OpsStatTile(
                    value: '${counts['pending'] ?? 0}',
                    label: _statusLabel(context, 'pending'),
                    highlighted: _status == 'pending',
                    color: AppColors.warningDark,
                    onTap: () => _set(status: 'pending'),
                  ),
                  OpsStatTile(
                    value: '${counts['approved'] ?? 0}',
                    label: _statusLabel(context, 'approved'),
                    highlighted: _status == 'approved',
                    color: AppColors.success,
                    onTap: () => _set(status: 'approved'),
                  ),
                  OpsStatTile(
                    value: '${counts['held'] ?? 0}',
                    label: _statusLabel(context, 'held'),
                    highlighted: _status == 'held',
                    color: AppColors.warningDark,
                    onTap: () => _set(status: 'held'),
                  ),
                  OpsStatTile(
                    value: '${counts['rejected'] ?? 0}',
                    label: _statusLabel(context, 'rejected'),
                    highlighted: _status == 'rejected',
                    color: AppColors.danger,
                    onTap: () => _set(status: 'rejected'),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  [
                    tr(context, 'القرارات في آخر $_days يوم', 'Decisions in the last $_days days'),
                    tr(context, 'قبول ${head.dbl('approveRate').toStringAsFixed(0)}%',
                        'approve ${head.dbl('approveRate').toStringAsFixed(0)}%'),
                    tr(context, 'رفض ${head.dbl('rejectRate').toStringAsFixed(0)}%',
                        'reject ${head.dbl('rejectRate').toStringAsFixed(0)}%'),
                    if (head.date('oldestPendingSince') != null)
                      tr(context, 'أقدم متعلّق من ${tmWaitedFor(context, head.date('oldestPendingSince')!)}',
                          'oldest waiting ${tmWaitedFor(context, head.date('oldestPendingSince')!)}'),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
              ],
              OpsChips(chips: [
                for (final s in _statuses)
                  OpsChipData(_statusLabel(context, s),
                      selected: _status == s, count: counts[s] as int?, onTap: () => _set(status: s)),
              ]),
              if (_status != 'pending')
                OpsSegmented(
                  labels: [
                    tr(context, '7 أيام', '7 days'),
                    tr(context, '30 يوم', '30 days'),
                    tr(context, '90 يوم', '90 days'),
                  ],
                  index: _dayOptions.indexOf(_days),
                  onChanged: (i) => _set(days: _dayOptions[i]),
                ),
              if (_status == 'pending' && (head?.objs('pendingBySub').isNotEmpty ?? false))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final g in head!.objs('pendingBySub'))
                      OpsBadge('${tmWorkSubLabel(context, g.str('sub'))}: ${g.integer('count')}', tone: OpsTone.info),
                  ]),
                ),
              OpsSearchField(
                hint: tr(context, 'بحث بالاسم أو الرقم', 'Search by name or number'),
                onChanged: _onSearch,
              ),
              if (_error != null && _items.isEmpty)
                OpsErrorView(message: _error!, onRetry: () => _load(reset: true))
              else if (!_loading && _items.isEmpty)
                OpsEmpty(
                  icon: _status == 'pending' ? Icons.task_alt_outlined : Icons.fact_check_outlined,
                  text: _status == 'pending'
                      ? tr(context, 'مفيش حاجة متعلّقة عنده', 'Nothing waiting for him')
                      : tr(context, 'مفيش قرارات في الفترة دي', 'No decisions in this period'),
                ),
              for (final item in _items)
                _status == 'pending'
                    ? _PendingCard(item: item, admin: _admin, onReassigned: () => _load(reset: true))
                    : TmActivityCard(item: item, showSupervisor: false),
              if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              if (head != null) ...[
                const SizedBox(height: 8),
                OpsButton(
                  label: tr(context, 'ملف المشرف', 'Supervisor file'),
                  icon: Icons.badge_outlined,
                  kind: OpsButtonKind.outline,
                  onPressed: () => pushPage<void>(context, TmSupervisorDetailScreen(supervisorId: widget.supervisorId)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Something waiting for the supervisor: what it is, title, owner, place and
/// how long it has waited. Couriers open the join request, ads and service
/// requests open their full data (view only; the decision stays his).
class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.item, this.admin = false, this.onReassigned});
  final Json item;

  /// الأدمن يقدر يسند العنصر لمشرف تاني من نفس القسم.
  final bool admin;
  final VoidCallback? onReassigned;

  /// زرار الإسناد للأدمن حسب نوع العنصر، أو null لو النوع ملوش إسناد من هنا.
  Future<bool> Function(BuildContext)? _reassign() {
    final id = item.integer('id');
    final sub = item.str('sub');
    if (adminReassignableSubs.contains(sub)) {
      return (context) => showAdminReviewReassignSheet(context, sub: sub, id: id);
    }
    if (sub == 'courier' || sub == 'courier_docs') {
      return (context) => showAssignCourierSupervisorSheet(context, courierId: id);
    }
    if (sub == 'merchant') {
      return (context) async {
        await pushPage<void>(context, TmMerchantsScreen(focusId: id, startWithAll: true));
        return true;
      };
    }
    return null;
  }

  /// The full-data screen for ads / service requests, or null.
  ({FullDataKind kind, String path, String label})? _fullData(BuildContext context) {
    final id = item.integer('id');
    return switch (item.str('sub')) {
      'ad' => (kind: FullDataKind.newAd, path: 'api/TrafficManager/ads/$id', label: tr(context, 'الإعلان كامل', 'Full ad')),
      'used_ad' => (kind: FullDataKind.usedAd, path: 'api/TrafficManager/ads/$id', label: tr(context, 'الإعلان كامل', 'Full ad')),
      'service' => (
          kind: FullDataKind.service,
          path: 'api/TrafficManager/services/$id',
          label: tr(context, 'طلب الخدمة كامل', 'Full service request')
        ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final since = item.date('since');
    final hours = item.integer('waitingHours');
    final city = item.obj('city').str('name');
    final courier = item.str('kind') == 'couriers';
    final price = item.dblOrNull('price');
    final full = _fullData(context);
    return OpsCard(
      onTap: courier
          ? () => pushPage<void>(
                context,
                CourierApplicantScreen(
                  id: item.integer('id'),
                  readOnly: true,
                  loader: () async => (await tmApi.courier(item.integer('id'))).map(CouriersModels.details),
                ),
              )
          : full == null
              ? null
              : () => pushPage<void>(context, FullDataScreen(kind: full.kind, path: full.path, title: full.label)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(tmWorkSubLabel(context, item.str('sub')), tone: OpsTone.info),
          const SizedBox(width: 6),
          Text('#${item.integer('id')}', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          const Spacer(),
          if (since != null)
            Text(tr(context, 'من ${tmWaitedFor(context, since)}', '${tmWaitedFor(context, since)} ago'),
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hours >= 24 ? AppColors.danger : AppColors.textSecondary)),
        ]),
        const SizedBox(height: 8),
        Text(item.str('title'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text(
          [
            item.str('owner'),
            city,
            if (price != null && price > 0) tr(context, '${price.toStringAsFixed(0)} ج', 'EGP ${price.toStringAsFixed(0)}'),
          ].where((x) => x.isNotEmpty).join(' · '),
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        if (item.str('note').isNotEmpty && !courier) ...[
          const SizedBox(height: 4),
          Text(item.str('note'),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
        if (admin && _reassign() != null) ...[
          const SizedBox(height: 8),
          OpsButton(
            label: item.str('sub') == 'merchant'
                ? tr(context, 'نقل التاجر لمشرف تاني', 'Move merchant to another supervisor')
                : tr(context, 'إسناد لمشرف تاني', 'Assign to another supervisor'),
            icon: Icons.swap_horiz_rounded,
            kind: OpsButtonKind.outline,
            onPressed: () async {
              if (await _reassign()!(context)) onReassigned?.call();
            },
          ),
        ],
        if (courier || full != null) ...[
          const SizedBox(height: 6),
          Row(children: [
            Text(
                courier
                    ? tr(context, 'اضغط لبيانات المندوب ومستنداته', 'Tap for courier details and documents')
                    : tr(context, 'اضغط لعرض البيانات كاملة', 'Tap for the full details'),
                style: TextStyle(fontSize: 11.5, color: AppColors.info, fontWeight: FontWeight.w700)),
            const Spacer(),
            Icon(Icons.chevron_left, size: 18, color: AppColors.textMuted),
          ]),
        ],
      ]),
    );
  }
}
