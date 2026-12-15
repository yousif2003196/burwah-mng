import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/assign_courier_tile.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/case_escalation.dart';

const _base = 'api/CouriersSupervisor/cod-orders';

typedef _Json = Map<String, dynamic>;

/// طلبات الدفع عند الاستلام اللي مستنية موافقة مشرف المناديب (`api/CouriersSupervisor/cod-orders`).
///
/// العميل لما يطلب كاش مع مندوب، الطلب مبيروحش للمحل ولا للمناديب غير لما مشرف المناديب بتاع منطقة الطلب
/// يتأكد إنه مش وهمي (رقمه وإيميله وعنوانه وطلباته اللي فاتت)، وبعدين:
/// - يقبله: يروح للمحل، ولما يجهز يظهر للمناديب المتاحين في المنطقة.
/// - يسنده لمندوب من مناديبه (بيرد خلال 7 دقايق).
/// - يرفضه بسبب: يتلغي والعربون يرجع للعميل.
///
/// - يصعّده بسبب: لمدير الحركة بتاعه، ومنه للمدير التنفيذي.
///
/// نفس الشاشة لمشرف المناديب (منطقته)، ومدير الحركة والمدير التنفيذي (المتصعّد ليهم بس)، والأدمن (الكل).
class CodApprovalsScreen extends StatefulWidget {
  const CodApprovalsScreen({super.key});

  @override
  State<CodApprovalsScreen> createState() => _CodApprovalsScreenState();
}

class _CodApprovalsScreenState extends State<CodApprovalsScreen> {
  OpsApi get _api => sl<OpsApi>();

  String _status = 'pending';
  bool _loading = true;
  String? _error;
  List<_Json> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final result = await OpsApi.guard(() async => asJsonList(await _api.get(_base, query: {'status': _status})));
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (list) => setState(() {
        _loading = false;
        _items = list;
      }),
    );
  }

  void _switch(String status) {
    if (_status == status) return;
    setState(() {
      _status = status;
      _items = const [];
    });
    _load();
  }

  Future<void> _open(int id) async {
    final changed = await pushPage<bool>(context, CodOrderDetailsScreen(orderId: id));
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _status == 'pending';
    return OpsPage(
      title: tr(context, 'طلبات الكاش', 'Cash orders'),
      subtitle: tr(context, 'الدفع عند الاستلام · محتاجة موافقتك', 'Cash on delivery · need your approval'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(tr(
              context,
              'طلب الدفع عند الاستلام مبيروحش للمحل ولا للمناديب غير لما توافق. راجع رقم العميل وطلباته اللي فاتت، '
                  'وبعدين اقبله (يروح للمناديب المتاحين في المنطقة) أو اسنده لمندوب أو ارفضه.',
              'Cash orders reach the store and couriers only after you approve. Check the customer, then approve, assign or reject.',
            )),
            OpsChips(chips: [
              OpsChipData(tr(context, 'مستنية موافقتي', 'Waiting'), selected: pending, count: pending ? _items.length : null,
                  onTap: () => _switch('pending')),
              OpsChipData(tr(context, 'اللي قررت فيها', 'Decided'), selected: !pending, onTap: () => _switch('decided')),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(
                text: pending ? tr(context, 'مفيش طلبات كاش مستنية 👌', 'No cash orders waiting') : tr(context, 'لسه ماقررتش في طلبات', 'No decisions yet'),
                icon: Icons.task_alt_rounded,
              )
            else if (pending)
              for (final d in _items) _CodOrderCard(order: d, onTap: () => _open(d.integer('id')))
            else
              for (final d in _items) _DecidedCard(row: d, onTap: () => _open(d.obj('order').integer('id'))),
          ],
        ),
      ),
    );
  }
}

/// كارت طلب مستني: العميل والمبلغ وتاريخه بسرعة، والتفاصيل في الشاشة اللي بعدها.
class _CodOrderCard extends StatelessWidget {
  const _CodOrderCard({required this.order, required this.onTap});

  final _Json order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = order;
    final customer = d.obj('customer');
    final history = d.obj('history');
    final flags = d.strs('flags');
    final risky = flags.any(_dangerFlags.contains);
    final escalated = escalationBadge(context, d);
    final deadline = d.flag('canAct', true) ? d.date('autoEscalateAt') : null;
    return OpsCard(
      onTap: onTap,
      borderColor: risky ? AppColors.dangerBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'طلب #${d.integer('id')} · ${money(d.dbl('cashDue'))} كاش', 'Order #${d.integer('id')} · ${money(d.dbl('cashDue'))} cash'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
          ),
          OpsBadge(tr(context, 'من ${d.integer('waitingMinutes')} د', '${d.integer('waitingMinutes')}m'),
              icon: Icons.schedule, tone: d.integer('waitingMinutes') >= 10 ? OpsTone.warning : OpsTone.neutral),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          OpsAvatar(name: customer.str('name'), image: customer.strOrNull('image'), size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(customer.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
              if (customer.str('phone').isNotEmpty)
                Text(customer.str('phone'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        if (d.str('storeName').isNotEmpty)
          Text(tr(context, 'من: ${d.str('storeName')} · ${d.integer('itemsCount')} صنف', 'From: ${d.str('storeName')} · ${d.integer('itemsCount')} items'),
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (d.str('dropoffAddress').isNotEmpty)
          Text(tr(context, 'إلى: ${d.str('dropoffAddress')}', 'To: ${d.str('dropoffAddress')}'),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(
            tr(context, '${history.integer('delivered')} طلب اتسلم', '${history.integer('delivered')} delivered'),
            icon: Icons.inventory_2_outlined,
            tone: history.integer('delivered') > 0 ? OpsTone.success : OpsTone.neutral,
          ),
          if (d.str('city').isNotEmpty || d.str('governorate').isNotEmpty)
            OpsBadge([d.str('city'), d.str('governorate')].where((s) => s.isNotEmpty).join(' · '), icon: Icons.place_outlined),
          for (final f in flags) _FlagBadge(flag: f, history: history),
          if (escalated != null) escalated,
          if (deadline != null) AutoEscalateCountdown(at: deadline),
        ]),
      ]),
    );
  }
}

class _DecidedCard extends StatelessWidget {
  const _DecidedCard({required this.row, required this.onTap});

  final _Json row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = row.obj('order');
    final decision = row.str('decision');
    final (label, tone) = switch (decision) {
      'approved' => (tr(context, 'قبلته', 'Approved'), OpsTone.success),
      'assigned' => (tr(context, 'قبلته وسندته', 'Assigned'), OpsTone.info),
      _ => (tr(context, 'رفضته', 'Rejected'), OpsTone.danger),
    };
    return OpsCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'طلب #${o.integer('id')} · ${money(o.dbl('total'))}', 'Order #${o.integer('id')} · ${money(o.dbl('total'))}'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.ink)),
          ),
          OpsBadge(label, tone: tone),
        ]),
        const SizedBox(height: 4),
        Text(o.obj('customer').str('name'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (row.str('note').isNotEmpty)
          Text(row.str('note'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        Text(
          [if (row.str('decidedBy').isNotEmpty) row.str('decidedBy'), '${dateOf(row.date('decidedAt'))} ${timeOf(row.date('decidedAt'))}',
            _statusLabel(context, row.str('currentStatus'))].join(' · '),
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ]),
    );
  }
}

/// علامات بتخلّي المشرف يدقق أكتر (السيرفر بيحسبها).
const _dangerFlags = {'mock_location', 'cash_blocked', 'no_show_before', 'many_cancelled', 'far_device'};

class _FlagBadge extends StatelessWidget {
  const _FlagBadge({required this.flag, required this.history});

  final String flag;
  final _Json history;

  @override
  Widget build(BuildContext context) {
    final (text, tone) = switch (flag) {
      'mock_location' => (tr(context, 'موقع مزيّف', 'Fake location'), OpsTone.danger),
      'cash_blocked' => (tr(context, 'ممنوع من الكاش', 'Cash blocked'), OpsTone.danger),
      'new_account' => (tr(context, 'حساب جديد', 'New account'), OpsTone.warning),
      'first_order' => (tr(context, 'أول طلب', 'First order'), OpsTone.warning),
      'no_show_before' => (tr(context, 'مستلمش قبل كده ${history.integer('noShow')} مرة', 'No-show ×${history.integer('noShow')}'), OpsTone.danger),
      'many_cancelled' => (tr(context, 'اتلغاله ${history.integer('cancelled')} طلب', '${history.integer('cancelled')} cancelled'), OpsTone.danger),
      'has_open_orders' => (tr(context, 'عنده طلبات مفتوحة', 'Has open orders'), OpsTone.warning),
      'far_device' => (tr(context, 'الموبايل بعيد عن المحل', 'Device far away'), OpsTone.danger),
      _ => (flag, OpsTone.neutral),
    };
    return OpsBadge(text, tone: tone, icon: tone == OpsTone.danger ? Icons.warning_amber_rounded : null);
  }
}

String _statusLabel(BuildContext context, String status) => switch (status) {
      'delivered' => tr(context, 'اتسلم', 'Delivered'),
      'cancelled' => tr(context, 'اتلغى', 'Cancelled'),
      'no_show' => tr(context, 'العميل مستلمش', 'No-show'),
      'on_the_way' => tr(context, 'في الطريق', 'On the way'),
      'in_progress' => tr(context, 'بيتجهز', 'In progress'),
      'awaiting_approval' => tr(context, 'مستني موافقة', 'Awaiting approval'),
      _ => tr(context, 'جديد', 'New'),
    };

OpsTone _statusTone(String status) => switch (status) {
      'delivered' => OpsTone.success,
      'cancelled' || 'no_show' => OpsTone.danger,
      'awaiting_approval' => OpsTone.warning,
      _ => OpsTone.info,
    };

/// تفاصيل طلب كاش: الطلب، وبيانات العميل كلها، وطلباته اللي فاتت، وأزرار القبول / الإسناد / الرفض.
class CodOrderDetailsScreen extends StatefulWidget {
  const CodOrderDetailsScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<CodOrderDetailsScreen> createState() => _CodOrderDetailsScreenState();
}

class _CodOrderDetailsScreenState extends State<CodOrderDetailsScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  _Json _d = const {};

  int get _id => widget.orderId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _d.isEmpty;
      _error = null;
    });
    final result = await OpsApi.guard(() async => asJson(await _api.get('$_base/$_id')));
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (data) => setState(() {
        _loading = false;
        _d = data;
      }),
    );
  }

  Future<void> _act(Future<OpsResult> Function() call) async {
    setState(() => _busy = true);
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(call);
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      _changed = true;
      Navigator.pop(context, true);
    } else {
      _load();
    }
  }

  Future<void> _approve() async {
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'قبول الطلب #$_id', 'Approve order #$_id'),
        subtitle: tr(sheet, 'هيروح للمحل، ولما يجهز يظهر للمناديب المتاحين في المنطقة', 'It goes to the store, then to available couriers'),
        icon: Icons.verified_outlined,
        iconTone: OpsTone.success,
        children: const [],
        actions: [
          OpsButton(label: tr(sheet, 'اقبل', 'Approve'), icon: Icons.check_rounded, onPressed: () => Navigator.pop(sheet, true)),
          OpsButton(label: tr(sheet, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    if (ok == true && mounted) await _act(() => _api.post('$_base/$_id/approve'));
  }

  Future<void> _reject() async {
    final controller = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => OpsSheetBody(
          title: tr(sheet, 'رفض الطلب #$_id', 'Reject order #$_id'),
          subtitle: tr(sheet, 'الطلب هيتلغي والعميل هيتبلغ بالسبب، والعربون (لو فيه) يرجع لمحفظته',
              'The order is cancelled, the customer is told why and gets any deposit back'),
          icon: Icons.block_rounded,
          iconTone: OpsTone.danger,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final p in const ['رقم الموبايل مش بيرد', 'بيانات العميل مش مظبوطة', 'العميل أكّد إنه ماطلبش', 'العنوان مش واضح أو وهمي', 'رفض استلام طلبات قبل كده'])
                  ActionChip(label: Text(p, style: const TextStyle(fontSize: 12)), onPressed: () => setSheet(() => controller.text = p)),
              ]),
            ),
            OpsField(
              label: tr(sheet, 'سبب الرفض', 'Reason'),
              controller: controller,
              hint: tr(sheet, 'العميل هيشوف السبب ده', 'The customer sees this'),
              maxLines: 3,
              onChanged: (_) => setSheet(() {}),
            ),
          ],
          actions: [
            OpsButton(
              label: tr(sheet, 'ارفض الطلب', 'Reject'),
              icon: Icons.block_rounded,
              kind: OpsButtonKind.danger,
              onPressed: controller.text.trim().length < 3 ? null : () => Navigator.pop(sheet, true),
            ),
            OpsButton(label: tr(sheet, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
          ],
        ),
      ),
    );
    final reason = controller.text.trim();
    // Disposed after the dialog's closing animation, which still uses it.
    Future<void>.delayed(const Duration(milliseconds: 600), controller.dispose);
    if (ok == true && mounted) await _act(() => _api.post('$_base/$_id/reject', {'reason': reason}));
  }

  Future<void> _escalate() async {
    final reason = await askEscalationReason(context, orderId: _id);
    if (reason != null && mounted) await _act(() => _api.post('$_base/$_id/escalate', {'reason': reason}));
  }

  Future<void> _assign() async {
    final result = await OpsApi.guard(() async => asJsonList(await _api.get('api/CouriersSupervisor/assign/orders/$_id/couriers')));
    if (!mounted) return;
    final couriers = result.fold((f) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
      return null;
    }, (list) => list);
    if (couriers == null) return;
    final picked = await showOpsSheet<int>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'اقبل واسند الطلب #$_id', 'Approve & assign #$_id'),
        subtitle: tr(sheet, 'مناديبك من الأقرب للمحل. المندوب عنده 7 دقايق يقبل.', 'Your couriers, nearest first. 7 minutes to accept.'),
        icon: Icons.two_wheeler,
        children: [
          if (couriers.isEmpty) OpsEmpty(text: tr(sheet, 'مفيش مناديب متاحين', 'No couriers available'), icon: Icons.two_wheeler),
          for (final c in couriers)
            AssignCourierTile(
              courier: c,
              onTap: c.str('state') == 'busy' || c.flag('atCashLimit') ? null : () => Navigator.pop(sheet, c.integer('id')),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _act(() => _api.post('$_base/$_id/assign', {'courierId': picked}));
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اتنسخ $text', 'Copied $text'))));
  }

  Future<void> _call(String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && mounted) _copy(phone);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: OpsPage(
        title: tr(context, 'طلب كاش #$_id', 'Cash order #$_id'),
        subtitle: tr(context, 'اتأكد إن الطلب مش وهمي', 'Make sure it is not fake'),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? OpsErrorView(message: _error!, onRetry: _load)
                : BrandRefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
                      children: _content(context),
                    ),
                  ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final d = _d;
    final c = d.obj('customer');
    final h = d.obj('history');
    final flags = d.strs('flags');
    final decision = d.objOrNull('decision');
    final awaiting = d.flag('awaiting');
    final deadline = d.date('autoEscalateAt');
    final phone = c.str('phone');
    final email = c.str('email');
    return [
      if (!awaiting)
        OpsNote(
          decision == null
              ? tr(context, 'الطلب ده مبقاش مستني موافقة (${_statusLabel(context, d.str('currentStatus'))}).', 'This order is no longer waiting.')
              : tr(context, 'اتاخد فيه قرار: ${decision.str('by')} · ${dateOf(decision.date('at'))} ${timeOf(decision.date('at'))}'
                  '${decision.str('note').isEmpty ? '' : '\n${decision.str('note')}'}', 'Decided by ${decision.str('by')}'),
          tone: OpsTone.info,
        ),
      EscalationNote(row: d),
      if (awaiting && d.flag('canAct', true) && deadline != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Align(alignment: AlignmentDirectional.centerStart, child: AutoEscalateCountdown(at: deadline)),
        ),
      if (flags.isNotEmpty)
        OpsCard(
          borderColor: flags.any(_dangerFlags.contains) ? AppColors.dangerBorder : AppColors.warningBorder,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'خلي بالك', 'Watch out'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final f in flags) _FlagBadge(flag: f, history: h)]),
            if (c.flag('cashBlocked') && c.str('cashBlockedReason').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(tr(context, 'سبب منع الكاش: ${c.str('cashBlockedReason')}', 'Cash blocked: ${c.str('cashBlockedReason')}'),
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            ],
          ]),
        ),
      // العميل
      OpsSectionTitle(tr(context, 'العميل', 'Customer')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            OpsAvatar(name: c.str('name'), image: c.strOrNull('image'), size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
                Text(
                  tr(context, 'مشترك من ${dateOf(c.date('joinedAt'))}', 'Joined ${dateOf(c.date('joinedAt'))}') +
                      (c.flag('isVerified') ? tr(context, ' · موثّق', ' · Verified') : ''),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          if (phone.isNotEmpty)
            _ContactRow(icon: Icons.phone_outlined, text: phone, onCopy: () => _copy(phone), onCall: () => _call(phone)),
          if (email.isNotEmpty) _ContactRow(icon: Icons.alternate_email, text: email, onCopy: () => _copy(email)),
          if (c.str('address').isNotEmpty)
            _ContactRow(icon: Icons.home_outlined, text: c.str('address'), onCopy: () => _copy(c.str('address')), ltr: false),
          if (c.str('city').isNotEmpty || c.str('governorate').isNotEmpty)
            _ContactRow(icon: Icons.place_outlined, text: [c.str('city'), c.str('governorate')].where((s) => s.isNotEmpty).join(' · '), ltr: false),
        ]),
      ),
      OpsStatsRow(tiles: [
        OpsStatTile(value: '${h.integer('delivered')}', label: tr(context, 'اتسلم', 'Delivered'), color: AppColors.success),
        OpsStatTile(value: '${h.integer('cancelled')}', label: tr(context, 'اتلغى', 'Cancelled'), color: h.integer('cancelled') > 0 ? AppColors.warning : null),
        OpsStatTile(value: '${h.integer('noShow')}', label: tr(context, 'مستلمش', 'No-show'), color: h.integer('noShow') > 0 ? AppColors.danger : null),
        OpsStatTile(value: '${h.integer('onlinePaid')}', label: tr(context, 'دفع أونلاين', 'Paid online')),
      ]),
      const SizedBox(height: 12),
      // الطلب
      OpsSectionTitle(tr(context, 'الطلب', 'Order')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 18, runSpacing: 10, children: [
            OpsInfo(tr(context, 'الإجمالي', 'Total'), money(d.dbl('total'))),
            OpsInfo(tr(context, 'هيتدفع كاش', 'Cash due'), money(d.dbl('cashDue'))),
            if (d.dbl('deposit') > 0) OpsInfo(tr(context, 'عربون مدفوع', 'Deposit paid'), money(d.dbl('deposit'))),
            OpsInfo(tr(context, 'وقت الطلب', 'Placed'), '${dateOf(d.date('createdAt'))} ${timeOf(d.date('createdAt'))}'),
          ]),
          const SizedBox(height: 10),
          if (d.str('storeName').isNotEmpty) _line(tr(context, 'من: ${d.str('storeName')}', 'From: ${d.str('storeName')}')),
          if (d.str('pickupAddress').isNotEmpty) _line(d.str('pickupAddress'), muted: true),
          if (d.str('dropoffAddress').isNotEmpty) _line(tr(context, 'التوصيل إلى: ${d.str('dropoffAddress')}', 'Deliver to: ${d.str('dropoffAddress')}')),
          if (d.dblOrNull('deviceDistanceKm') != null)
            _line(
              tr(context, 'الموبايل كان على بعد ${d.dbl('deviceDistanceKm').toStringAsFixed(1)} كم من المحل وقت الطلب',
                  'Device was ${d.dbl('deviceDistanceKm').toStringAsFixed(1)} km from the store'),
              muted: true,
            ),
          const Divider(height: 20),
          for (final i in d.objs('items'))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Expanded(
                  child: Text('${i.integer('quantity')} × ${i.str('name')}',
                      style: TextStyle(
                        fontSize: 13,
                        color: i.flag('cancelled') ? AppColors.textMuted : AppColors.ink,
                        decoration: i.flag('cancelled') ? TextDecoration.lineThrough : null,
                      )),
                ),
                Text(money(i.dbl('price') * i.integer('quantity')), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              ]),
            ),
        ]),
      ),
      // الطلبات اللي فاتت
      OpsSectionTitle(tr(context, 'طلباته اللي فاتت (${h.integer('total')})', 'Previous orders (${h.integer('total')})')),
      if (d.objs('previousOrders').isEmpty)
        OpsEmpty(text: tr(context, 'ده أول طلب ليه', 'This is the first order'), icon: Icons.new_releases_outlined)
      else
        for (final p in d.objs('previousOrders'))
          OpsCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    tr(context, '#${p.integer('id')} · ${money(p.dbl('total'))}', '#${p.integer('id')} · ${money(p.dbl('total'))}') +
                        (p.str('storeName').isEmpty ? '' : ' · ${p.str('storeName')}'),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.ink),
                  ),
                  Text(
                    [
                      dateOf(p.date('createdAt')),
                      p.flag('cash') ? tr(context, 'كاش', 'Cash') : tr(context, 'أونلاين', 'Online'),
                      if (p.flag('isPickup')) tr(context, 'استلام من الفرع', 'Pickup'),
                      if (!p.flag('isPickup') && p.str('address').isNotEmpty) p.str('address'),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              OpsBadge(_statusLabel(context, p.str('status')), tone: _statusTone(p.str('status'))),
            ]),
          ),
      // متصعّد لحد تاني: القرار عنده هو.
      if (awaiting && !d.flag('canAct', true))
        OpsNote(tr(context, 'القرار دلوقتي مش عندك، هيوصلك إشعار باللي اتقرر.', 'Someone else is deciding; you will be notified.')),
      if (awaiting && d.flag('canAct', true)) ...[
        const SizedBox(height: 12),
        OpsButtonRow(children: [
          OpsButton(label: tr(context, 'اقبل', 'Approve'), icon: Icons.check_rounded, busy: _busy, onPressed: _busy ? null : _approve),
          OpsButton(
              label: tr(context, 'اسند لمندوب', 'Assign'), icon: Icons.two_wheeler, kind: OpsButtonKind.tonal, onPressed: _busy ? null : _assign),
        ]),
        const SizedBox(height: 8),
        OpsButton(label: tr(context, 'ارفض', 'Reject'), icon: Icons.block_rounded, kind: OpsButtonKind.danger, onPressed: _busy ? null : _reject),
        if (d.flag('canEscalate')) ...[
          const SizedBox(height: 8),
          OpsButton(
              label: tr(context, 'تصعيد', 'Escalate'), icon: Icons.trending_up, kind: OpsButtonKind.outline, onPressed: _busy ? null : _escalate),
        ],
      ],
    ];
  }

  Widget _line(String text, {bool muted = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text, style: TextStyle(fontSize: muted ? 12 : 13, color: muted ? AppColors.textMuted : AppColors.textSecondary)),
      );
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.text, this.onCopy, this.onCall, this.ltr = true});

  final IconData icon;
  final String text;
  final VoidCallback? onCopy;
  final VoidCallback? onCall;
  final bool ltr;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                textDirection: ltr ? TextDirection.ltr : null,
                textAlign: TextAlign.start,
                style: TextStyle(fontSize: 13.5, color: AppColors.ink, fontWeight: FontWeight.w600)),
          ),
          if (onCall != null)
            InkWell(onTap: onCall, child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.call, size: 18, color: AppColors.success))),
          if (onCopy != null)
            InkWell(onTap: onCopy, child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.copy, size: 16, color: AppColors.info))),
        ]),
      );
}

/// شارة في شاشة الإسناد: عدد طلبات الكاش اللي مستنية موافقة، وبتفتح الشاشة.
class CodApprovalsBanner extends StatefulWidget {
  const CodApprovalsBanner({super.key});

  @override
  State<CodApprovalsBanner> createState() => _CodApprovalsBannerState();
}

class _CodApprovalsBannerState extends State<CodApprovalsBanner> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() async => sl<OpsApi>().get('$_base/count'));
    if (!mounted) return;
    r.fold((_) {}, (v) => setState(() => _count = v is num ? v.toInt() : 0));
  }

  @override
  Widget build(BuildContext context) {
    if (_count <= 0) return const SizedBox.shrink();
    return OpsCard(
      borderColor: AppColors.warningBorder,
      onTap: () async {
        await pushPage<void>(context, const CodApprovalsScreen());
        _load();
      },
      child: Row(children: [
        Icon(Icons.payments_outlined, color: AppColors.warning),
        const SizedBox(width: 10),
        Expanded(
          child: Text(tr(context, '$_count طلب كاش مستني موافقتك', '$_count cash orders need your approval'),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
        ),
        Icon(Icons.chevron_left, color: AppColors.textMuted),
      ]),
    );
  }
}
