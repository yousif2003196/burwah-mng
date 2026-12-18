import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// Admin / head supervisor: customers whose cash on delivery and store pickup were locked after an order
/// they didn't receive (NoShow), with how many orders each completed paid online, and "unlock".
/// Unlocking only clears the lock: the 2-online-orders and in-range rules still apply.
class AdminCashBlockedScreen extends StatefulWidget {
  const AdminCashBlockedScreen({super.key, this.focusId});

  /// The customer a notification pointed at: they come first, outlined.
  final int? focusId;

  @override
  State<AdminCashBlockedScreen> createState() => _AdminCashBlockedScreenState();
}

class _AdminCashBlockedScreenState extends State<AdminCashBlockedScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _users = const [];
  final Set<int> _busy = {};
  String _search = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _users.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => await _api.get(ApiEndpoints.adminCashBlockedUsers, query: {'search': _search.trim()}));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (data) => setState(() {
        _loading = false;
        _users = focusFirst(data is List ? data.whereType<Map<String, dynamic>>().toList() : const <Map<String, dynamic>>[],
            widget.focusId, (u) => u.integer('id'));
      }),
    );
  }

  void _onSearch(String text) {
    _search = text;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _unblock(Map<String, dynamic> u) async {
    final id = u.integer('id');
    final name = u.str('fullName').isEmpty ? '#$id' : u.str('fullName');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'فك قفل الكاش عن $name؟', 'Unlock cash for $name?')),
        content: Text(tr(
          ctx,
          'العميل هيقدر يطلب بالدفع عند الاستلام أو الاستلام من الفرع تاني، بشرط يكون كمّل طلبين أونلاين ويكون في نطاق التاجر.',
          'The customer can use cash on delivery / store pickup again, as long as they completed 2 online orders and are in the store\'s range.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(ctx, 'فك القفل', 'Unlock'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(id));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post(ApiEndpoints.adminCashUnblock(id)));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    }, successFallback: tr(context, 'اتفك القفل', 'Unlocked'));
    if (!mounted) return;
    setState(() {
      _busy.remove(id);
      if (done) _users = [for (final x in _users) if (x.integer('id') != id) x];
    });
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حسابات الكاش المقفول', 'Cash-locked accounts'),
      subtitle: tr(context, 'عملاء اتقفل عليهم الدفع عند الاستلام بسبب طلب ماتستلمش', 'Customers locked out of cash after a not-received order'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsSearchField(hint: tr(context, 'ابحث بالاسم أو الموبايل', 'Search by name or phone'), onChanged: _onSearch),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_users.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش حسابات كاش مقفولة', 'No cash-locked accounts'), icon: Icons.lock_open_rounded)
            else
              for (final u in _users) _row(u),
          ],
        ),
      ),
    );
  }

  Widget _row(Map<String, dynamic> u) {
    final id = u.integer('id');
    final at = u.date('cashBlockedAt');
    final orderId = u.integer('cashBlockedOrderId');
    final reason = u.str('cashBlockedReason');
    final online = u.integer('completedOnlineOrders');
    final muted = TextStyle(fontSize: 11.5, color: AppColors.textMuted);
    return OpsCard(
      focused: widget.focusId != null && u.integer('id') == widget.focusId,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              u.str('fullName').isEmpty ? '#$id' : u.str('fullName'),
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink),
            ),
          ),
          OpsBadge(tr(context, '$online طلب أونلاين', '$online online orders'), tone: online >= 2 ? OpsTone.success : OpsTone.warning),
        ]),
        if (u.str('phoneNumber').isNotEmpty)
          Text(u.str('phoneNumber'), textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: muted),
        if (orderId > 0 || at != null)
          Text(
            [
              if (orderId > 0) tr(context, 'آخر طلب ماتستلمش: #$orderId', 'Last not-received order: #$orderId'),
              if (at != null) '${at.toLocal().year}/${at.toLocal().month}/${at.toLocal().day}',
            ].join(' · '),
            style: muted,
          ),
        if (reason.isNotEmpty) Text(reason, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        OpsButton(
          label: tr(context, 'فك القفل', 'Unlock'),
          icon: Icons.lock_open_rounded,
          busy: _busy.contains(id),
          onPressed: _busy.contains(id) ? null : () => _unblock(u),
        ),
      ]),
    );
  }
}
