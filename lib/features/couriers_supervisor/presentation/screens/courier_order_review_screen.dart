import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/case_escalation.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

/// مراجعة طلبات المناديب (نظام مرسول): بعد ما المندوب يسلّم الطلب بصورة،
/// مستحقاته بتتعلّق لحد ما:
/// 1) مشرف المناديب يراجع صور الاستلام والتسليم وبيانات الطلب ويأكد إن الطلب تم،
///    أو يعلّم إن فيه مشكلة ويتواصل مع المندوب والعميل والتاجر (مفيش رفض)،
/// 2) المدير المالي يأكد إن الفلوس دخلت محفظة التطبيق، فالمبلغ يتوزع بين المندوب والتطبيق.
///
/// نفس الشاشة للمشرف والمالية والأدمن والمدير التنفيذي؛ السيرفر بيحدد مين يقدر يعمل إيه.
class CourierOrderReviewScreen extends StatefulWidget {
  const CourierOrderReviewScreen({super.key, this.canSupervise = true, this.canFinance = false, this.embedded = false});

  /// مشرف المناديب / المدير التنفيذي / الأدمن: تأكيد الطلب أو الإبلاغ عن مشكلة.
  final bool canSupervise;

  /// المدير المالي / الأدمن: تأكيد إن الفلوس دخلت محفظة التطبيق.
  final bool canFinance;

  /// معروضة كتبويب جوه شاشة تانية (من غير شريط العنوان).
  final bool embedded;

  @override
  State<CourierOrderReviewScreen> createState() => _CourierOrderReviewScreenState();
}

const _base = 'api/CourierReview';

class _CourierOrderReviewScreenState extends State<CourierOrderReviewScreen> {
  OpsApi get _api => sl<OpsApi>();

  late String _stage = widget.canFinance && !widget.canSupervise ? 'finance' : 'supervisor';
  bool _loading = true;
  String? _error;
  List<_Json> _items = const [];
  _Json _counts = const {};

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
    final result = await OpsApi.guard(() async {
      final list = asJsonList(await _api.get(_base, query: {'stage': _stage, 'pageSize': 100}));
      final counts = asJson(await _api.get('$_base/Counts'));
      return (list: list, counts: counts);
    });
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (r) => setState(() {
        _loading = false;
        _items = r.list;
        _counts = r.counts;
      }),
    );
  }

  void _select(String stage) {
    if (_stage == stage) return;
    setState(() {
      _stage = stage;
      _items = const [];
    });
    _load();
  }

  Future<void> _open(_Json row) async {
    final changed = await pushPage<bool>(
      context,
      CourierOrderReviewDetailsScreen(
        orderId: row.integer('orderId'),
        canSupervise: widget.canSupervise,
        canFinance: widget.canFinance,
      ),
    );
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return opsPageOrBody(
      embedded: widget.embedded,
      title: tr(context, 'مراجعة طلبات المناديب', 'Courier order review'),
      subtitle: tr(context, 'صور الاستلام والتسليم ومستحقات المندوب', 'Pickup / delivery photos and courier pay'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(widget.canFinance
                ? tr(context,
                    'مستحقات المندوب بتتعلّق بعد التسليم: مشرف المناديب يراجع الصور والبيانات ويأكد، وبعدها المدير المالي يأكد إن الفلوس دخلت محفظة التطبيق، فالمبلغ يتوزع بين المندوب والتطبيق.',
                    "The courier's share is held after delivery: the couriers supervisor checks the photos and confirms, then finance confirms the money reached the app wallet and the amount is split.")
                : tr(context,
                    'راجع صور الاستلام والتسليم وبيانات الطلب وأكّد إن الطلب اتسلّم، أو بلّغ عن مشكلة. الحسابات بعد كده عند المدير المالي.',
                    'Check the pickup/delivery photos and order details, then confirm or report an issue. Finance handles the money afterwards.')),
            OpsChips(chips: [
              OpsChipData(tr(context, 'مستني المشرف', 'Awaiting supervisor'),
                  selected: _stage == 'supervisor', count: _counts.integer('supervisor'), onTap: () => _select('supervisor')),
              OpsChipData(tr(context, 'فيه مشكلة', 'Has an issue'),
                  selected: _stage == 'issue', count: _counts.integer('issue'), onTap: () => _select('issue')),
              OpsChipData(tr(context, 'مستني المالية', 'Awaiting finance'),
                  selected: _stage == 'finance', count: _counts.integer('finance'), onTap: () => _select('finance')),
              OpsChipData(tr(context, 'اتصرفت', 'Paid'), selected: _stage == 'done', onTap: () => _select('done')),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش طلبات هنا 👌', 'Nothing here'), icon: Icons.task_alt_rounded)
            else
              for (final row in _items) _card(row),
          ],
        ),
      ),
    );
  }

  Widget _card(_Json d) {
    final id = d.integer('orderId');
    final photo = d.str('deliveryPhotoUrl');
    final escalated = escalationBadge(context, d);
    return OpsCard(
      onTap: () => _open(d),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 64,
            height: 64,
            child: photo.isEmpty
                ? ColoredBox(color: AppColors.infoLight, child: Icon(Icons.photo_outlined, color: AppColors.textMuted))
                : Image.network(photo, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: AppColors.textMuted)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'طلب #$id · ${money(d.dbl('total'))}', 'Order #$id · ${money(d.dbl('total'))}'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(tr(context, 'المندوب: ${d.str('courierName', '—')}', 'Courier: ${d.str('courierName', '—')}'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            Text(tr(context, 'العميل: ${d.str('customerName', '—')}', 'Customer: ${d.str('customerName', '—')}'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (widget.canFinance)
                OpsBadge(tr(context, 'نصيب المندوب ${money(d.dbl('courierNet'))}', 'Courier ${money(d.dbl('courierNet'))}'),
                    icon: Icons.delivery_dining_outlined, tone: OpsTone.info),
              OpsBadge(d.str('paymentMethod') == 'Cash' ? tr(context, 'كاش', 'Cash') : tr(context, 'إلكتروني', 'Online'),
                  icon: Icons.payments_outlined),
              // المالية: فلوس الطلب وصلت حساب التطبيق في السجل ولا لسه.
              if (widget.canFinance && d.objOrNull('moneyIn') != null)
                d.obj('moneyIn').flag('received')
                    ? OpsBadge(tr(context, 'الفلوس وصلت حساب التطبيق', 'Money in app account'),
                        icon: Icons.verified_outlined, tone: OpsTone.success)
                    : OpsBadge(tr(context, 'الفلوس لسه ما وصلتش', 'Money not in yet'),
                        icon: Icons.hourglass_bottom_rounded, tone: OpsTone.warning),
              OpsBadge(tr(context, 'اتسلّم ${ago(context, d.date('deliveredAt'))}', 'Delivered ${ago(context, d.date('deliveredAt'))}'),
                  icon: Icons.schedule),
              if (d.flag('customerDisputed'))
                OpsBadge(tr(context, 'العميل بلّغ إنه ما استلمش', 'Customer says not received'), tone: OpsTone.danger),
              if (escalated != null) escalated,
            ]),
            if (d.str('issueNote').isNotEmpty) ...[
              const SizedBox(height: 6),
              OpsNote(tr(context, 'المشكلة: ${d.str('issueNote')}', 'Issue: ${d.str('issueNote')}'),
                  tone: OpsTone.warning, margin: EdgeInsets.zero),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// تفاصيل طلب للمراجعة: الصور، والمبالغ، والتواصل، والإجراءات.
class CourierOrderReviewDetailsScreen extends StatefulWidget {
  const CourierOrderReviewDetailsScreen({super.key, required this.orderId, required this.canSupervise, required this.canFinance});

  final int orderId;
  final bool canSupervise;
  final bool canFinance;

  @override
  State<CourierOrderReviewDetailsScreen> createState() => _CourierOrderReviewDetailsScreenState();
}

class _CourierOrderReviewDetailsScreenState extends State<CourierOrderReviewDetailsScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  _Json _d = const {};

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
    final result = await OpsApi.guard(() async => asJson(await _api.get('$_base/${widget.orderId}')));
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

  Future<void> _act(String path, [Object? body]) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/${widget.orderId}/$path', body));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _changed = true;
      _load();
    }
  }

  Future<void> _escalate() async {
    final reason = await askEscalationReason(context, orderId: widget.orderId);
    if (reason != null && mounted) await _act('Escalate', {'note': reason});
  }

  /// المتصعّد لحد تاني: القرار عنده هو (السيرفر بيحدد).
  bool get _canSupervise => widget.canSupervise && _d.flag('canAct', true);

  Future<void> _reportIssue() async {
    final note = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'الطلب #${widget.orderId} فيه مشكلة', 'Order #${widget.orderId} has an issue'),
        subtitle: tr(sheet, 'مستحقات المندوب بتفضل معلّقة لحد ما تحلها', "The courier's pay stays held until you solve it"),
        icon: Icons.report_problem_outlined,
        iconTone: OpsTone.warning,
        children: [
          OpsNote(tr(sheet,
              'المندوب والعميل والتاجر هيوصلهم إشعار إنك هتتواصل معاهم. بعد ما تحل المشكلة اضغط «اتحلت» وبعدين أكّد الطلب.',
              'The courier, customer and store are told you will contact them. Once solved, mark it solved and confirm the order.')),
          OpsField(
            label: tr(sheet, 'المشكلة', 'Issue'),
            controller: note,
            hint: tr(sheet, 'مثلاً: صورة التسليم مش واضحة', 'e.g. the delivery photo is unclear'),
            maxLines: 4,
          ),
        ],
        actions: [
          OpsButton(
            label: tr(sheet, 'سجّل المشكلة', 'Report issue'),
            icon: Icons.send_rounded,
            kind: OpsButtonKind.warning,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act('Issue', {'note': note.text.trim()});
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: OpsPage(
        title: tr(context, 'طلب #${widget.orderId}', 'Order #${widget.orderId}'),
        subtitle: tr(context, 'مراجعة الصور والمستحقات', 'Photos and pay review'),
        body: BrandRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
            children: _loading
                ? [const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))]
                : _error != null
                    ? [OpsErrorView(message: _error!, onRetry: _load)]
                    : _body(context),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final d = _d;
    final stage = d.str('stage');
    final courier = d.obj('courier');
    final customer = d.obj('customer');
    final stores = d.objs('stores');
    final (stageLabel, stageTone) = switch (stage) {
      'issue' => (tr(context, 'فيه مشكلة', 'Has an issue'), OpsTone.warning),
      'finance' => (tr(context, 'مستني المدير المالي', 'Awaiting finance'), OpsTone.info),
      'done' => (tr(context, 'اتصرفت المستحقات', 'Paid'), OpsTone.success),
      _ => (tr(context, 'مستني مشرف المناديب', 'Awaiting supervisor'), OpsTone.neutral),
    };
    return [
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(money(d.dbl('total')), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: AppColors.ink)),
            ),
            OpsBadge(stageLabel, tone: stageTone),
          ]),
          // توزيع الأجرة (نصيب التطبيق / المندوب) للمالية والأدمن بس.
          if (widget.canFinance) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: OpsInfo(tr(context, 'أجرة التوصيل', 'Delivery fee'), money(d.dbl('courierFee')))),
              Expanded(child: OpsInfo(tr(context, 'نصيب التطبيق', 'App share'), money(d.dbl('appCommission')))),
              Expanded(child: OpsInfo(tr(context, 'نصيب المندوب', 'Courier share'), money(d.dbl('courierNet')))),
            ]),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OpsInfo(tr(context, 'الدفع', 'Payment'),
                  d.str('paymentMethod') == 'Cash' ? tr(context, 'كاش مع المندوب', 'Cash with courier') : tr(context, 'إلكتروني', 'Online')),
            ),
            Expanded(child: OpsInfo(tr(context, 'اتسلّم', 'Delivered'), ago(context, d.date('deliveredAt')))),
          ]),
          if (d.str('dropoffAddress').isNotEmpty) ...[
            const SizedBox(height: 10),
            OpsInfo(tr(context, 'عنوان التسليم', 'Drop-off address'), d.str('dropoffAddress')),
          ],
        ]),
      ),
      if (d.flag('customerDisputed'))
        OpsNote(
            tr(context, 'العميل بلّغ إنه ما استلمش: ${d.str('customerDisputeNote', '—')}',
                'Customer says not received: ${d.str('customerDisputeNote', '—')}'),
            tone: OpsTone.danger),
      if (stage == 'issue')
        OpsNote(
            tr(context, 'المشكلة (${d.str('issueBy', '—')}): ${d.str('issueNote')}', 'Issue (${d.str('issueBy', '—')}): ${d.str('issueNote')}'),
            tone: OpsTone.warning),
      EscalationNote(row: d),
      if (widget.canFinance && d.objOrNull('moneyIn') != null) ..._moneyIn(context, d.obj('moneyIn')),
      OpsSectionTitle(tr(context, 'صورة التسليم للعميل', 'Delivery photo')),
      _Photo(url: d.str('deliveryPhotoUrl'), title: tr(context, 'صورة التسليم', 'Delivery photo')),
      const SizedBox(height: 12),
      OpsSectionTitle(tr(context, 'الاستلام من المحلات', 'Pickups')),
      for (final s in stores)
        OpsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(s.str('name', '—'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
              ),
              if (s.flag('cancelled')) OpsBadge(tr(context, 'المحل رفض', 'Store declined'), tone: OpsTone.danger),
            ]),
            const SizedBox(height: 4),
            for (final i in s.objs('items'))
              Text('• ${i.str('name')} × ${i.integer('quantity')}', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            if (!s.flag('cancelled'))
              _Photo(url: s.str('pickupPhotoUrl'), title: tr(context, 'صورة الإيصال / المنتج', 'Receipt / product photo'), height: 150),
            const SizedBox(height: 8),
            _ContactRow(
              label: s.flag('isMerchant') ? tr(context, 'التاجر', 'Store') : tr(context, 'البائع', 'Seller'),
              name: s.str('name'),
              phone: s.str('phone'),
              userId: s.integer('id'),
              canChat: widget.canSupervise && stage == 'issue',
            ),
          ]),
        ),
      OpsSectionTitle(tr(context, 'التواصل', 'Contact')),
      OpsCard(
        child: Column(children: [
          _ContactRow(
            label: tr(context, 'المندوب', 'Courier'),
            name: courier.str('name'),
            phone: courier.str('phone'),
            userId: courier.integer('id'),
            canChat: widget.canSupervise,
          ),
          const Divider(height: 18),
          _ContactRow(
            label: tr(context, 'العميل', 'Customer'),
            name: customer.str('name'),
            phone: customer.str('phone'),
            userId: customer.integer('id'),
            canChat: widget.canSupervise && stage == 'issue',
          ),
        ]),
      ),
      if (d.str('supervisorConfirmedBy').isNotEmpty || d.str('financeConfirmedBy').isNotEmpty)
        OpsNote([
          if (d.str('supervisorConfirmedBy').isNotEmpty)
            tr(context, 'أكّده مشرف المناديب: ${d.str('supervisorConfirmedBy')} (${ago(context, d.date('supervisorConfirmedAt'))})',
                'Confirmed by supervisor: ${d.str('supervisorConfirmedBy')}'),
          if (d.str('financeConfirmedBy').isNotEmpty)
            tr(context, 'أكّده المدير المالي: ${d.str('financeConfirmedBy')} (${ago(context, d.date('financeConfirmedAt'))})',
                'Confirmed by finance: ${d.str('financeConfirmedBy')}'),
        ].join('\n'), tone: OpsTone.success),
      const SizedBox(height: 8),
      ..._actions(context, stage),
    ];
  }

  /// المالية: فلوس الطلب وصلت حساب التطبيق؟ (إلكتروني: اتدفع. كاش: إيداعات المندوب المتأكدة بتغطيه.)
  List<Widget> _moneyIn(BuildContext context, _Json m) {
    final received = m.flag('received');
    final isCash = m.str('kind') == 'cash';
    final deposits = m.objs('deposits');
    String statusAr(String s) => switch (s) { 'confirmed' => 'اتأكد', 'rejected' => 'اترفض', _ => 'بيتراجع' };
    return [
      OpsSectionTitle(tr(context, 'وصول الفلوس لحساب التطبيق', 'Money in the app account')),
      OpsCard(
        borderColor: received ? null : AppColors.warning,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(received ? Icons.verified_rounded : Icons.hourglass_bottom_rounded,
                color: received ? AppColors.success : AppColors.warningDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text(m.str('label'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.ink)),
            ),
          ]),
          const SizedBox(height: 10),
          if (isCash) ...[
            Row(children: [
              Expanded(child: OpsInfo(tr(context, 'كاش الطلب', 'Order cash'), money(m.dbl('expected')))),
              Expanded(child: OpsInfo(tr(context, 'وصل حساب التطبيق', 'In app account'), money(m.dbl('inApp')))),
            ]),
            if (m.dbl('pendingDeposit') > 0 || m.dbl('withSupervisor') > 0 || m.dbl('withCourier') > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (m.dbl('pendingDeposit') > 0)
                  Expanded(child: OpsInfo(tr(context, 'إيداع بيتراجع', 'Deposit pending'), money(m.dbl('pendingDeposit')))),
                if (m.dbl('withSupervisor') > 0)
                  Expanded(child: OpsInfo(tr(context, 'مع مشرف المناديب', 'With supervisor'), money(m.dbl('withSupervisor')))),
                if (m.dbl('withCourier') > 0)
                  Expanded(child: OpsInfo(tr(context, 'لسه مع المندوب', 'Still with courier'), money(m.dbl('withCourier')))),
              ]),
            ],
          ] else
            Row(children: [
              Expanded(child: OpsInfo(tr(context, 'المبلغ', 'Amount'), money(m.dbl('expected')))),
              if (m.str('reference').isNotEmpty) Expanded(child: OpsInfo(tr(context, 'رقم العملية', 'Reference'), m.str('reference'))),
              if (m.date('paidAt') != null) Expanded(child: OpsInfo(tr(context, 'اتدفع', 'Paid'), ago(context, m.date('paidAt')))),
            ]),
          if (deposits.isNotEmpty) ...[
            const Divider(height: 20),
            Text(tr(context, 'إيداعات المندوب في حساب التطبيق', "Courier's deposits"),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            for (final dep in deposits)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '${money(dep.dbl('amount'))}${dep.str('reference').isNotEmpty ? ' · ${dep.str('reference')}' : ''} · ${ago(context, dep.date('createdAt'))}',
                      style: TextStyle(fontSize: 12.5, color: AppColors.ink),
                    ),
                  ),
                  OpsBadge(
                    isArabic(context) ? statusAr(dep.str('status')) : dep.str('status'),
                    tone: switch (dep.str('status')) { 'confirmed' => OpsTone.success, 'rejected' => OpsTone.danger, _ => OpsTone.warning },
                  ),
                ]),
              ),
          ],
          if (isCash && m.dbl('pendingDeposit') > 0) ...[
            const SizedBox(height: 10),
            OpsButton(
              label: tr(context, 'راجع إيداعات العهدة', 'Review custody deposits'),
              icon: Icons.receipt_long_outlined,
              kind: OpsButtonKind.outline,
              onPressed: () async {
                await pushPage<void>(context, const CustodyDepositsScreen());
                if (mounted) _load();
              },
            ),
          ],
        ]),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _actions(BuildContext context, String stage) {
    final escalate = [
      if (_d.flag('canEscalate')) ...[
        const SizedBox(height: 8),
        OpsButton(
          label: tr(context, 'تصعيد', 'Escalate'),
          icon: Icons.trending_up,
          kind: OpsButtonKind.outline,
          busy: _busy,
          onPressed: _escalate,
        ),
      ],
    ];
    if ((stage == 'supervisor' || stage == 'issue') && widget.canSupervise && !_canSupervise) {
      return [
        OpsNote(tr(context, 'القرار دلوقتي مش عندك، هيوصلك إشعار باللي اتقرر.', 'Someone else is deciding; you will be notified.')),
      ];
    }
    if (stage == 'supervisor' && _canSupervise) {
      return [
        OpsButtonRow(children: [
          OpsButton(
            label: tr(context, 'الطلب تم، أكّد', 'Confirm order'),
            icon: Icons.verified_outlined,
            busy: _busy,
            onPressed: () => _act('Confirm'),
          ),
          OpsButton(
            label: tr(context, 'فيه مشكلة', 'Has an issue'),
            icon: Icons.report_problem_outlined,
            kind: OpsButtonKind.warning,
            busy: _busy,
            onPressed: _reportIssue,
          ),
        ]),
        ...escalate,
      ];
    }
    if (stage == 'issue' && _canSupervise) {
      return [
        OpsButton(
          label: tr(context, 'المشكلة اتحلت', 'Issue solved'),
          icon: Icons.task_alt_rounded,
          busy: _busy,
          onPressed: () => _act('Issue/Resolve'),
        ),
        ...escalate,
      ];
    }
    if (stage == 'finance' && widget.canFinance) {
      final received = _d.obj('moneyIn').flag('received');
      // الأدمن (canSupervise كمان) مفيش عليه قيود؛ المشرف المالي بيأكد بس لما السجل يبيّن إن الفلوس وصلت.
      final allowed = received || widget.canSupervise;
      return [
        OpsNote(
          received
              ? tr(context, 'السجل بيبيّن إن فلوس الطلب وصلت حساب التطبيق. راجعها وأكّد عشان نصيب المندوب ينزل محفظته ونصيب التطبيق يتسجل.',
                  "The ledger shows the order's money reached the app account. Review and confirm to pay the courier and record the app share.")
              : tr(context, 'فلوس الطلب لسه ما وصلتش حساب التطبيق في السجل. أكّد إيداع المندوب الأول من «إيداعات العهدة»، وبعدها الطلب يبقى جاهز للتأكيد.',
                  "The order's money isn't in the app account yet. Confirm the courier's deposit first, then this order can be confirmed."),
          tone: received ? OpsTone.success : OpsTone.warning,
        ),
        OpsButton(
          label: tr(context, 'الإيداع تم، أكّد ووزّع المبلغ', 'Deposit received, confirm and split'),
          icon: Icons.account_balance_wallet_outlined,
          busy: _busy,
          onPressed: allowed ? () => _act('FinanceConfirm') : null,
        ),
      ];
    }
    return const [];
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.title, this.height = 220});

  final String url;
  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      return OpsNote(tr(context, 'مفيش صورة', 'No photo'), tone: OpsTone.warning, margin: EdgeInsets.zero);
    }
    return InkWell(
      onTap: () => openDocument(context, url, title),
      borderRadius: BorderRadius.circular(14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Image.network(url, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted))),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.label, required this.name, required this.phone, required this.userId, required this.canChat});

  final String label;
  final String name;
  final String phone;
  final int userId;
  final bool canChat;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text(name.isEmpty ? '—' : name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.ink)),
          if (phone.isNotEmpty) Text(phone, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
      ),
      if (phone.isNotEmpty)
        IconButton(
          tooltip: tr(context, 'اتصال', 'Call'),
          icon: Icon(Icons.call_outlined, color: AppColors.primaryDark),
          onPressed: () => callPhone(context, phone),
        ),
      if (canChat && userId > 0)
        IconButton(
          tooltip: tr(context, 'محادثة', 'Chat'),
          icon: Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primaryDark),
          onPressed: () => openDirectChat(context, userId: userId, title: name.isEmpty ? label : name, subtitle: label),
        ),
    ]);
  }
}

typedef _Json = Map<String, dynamic>;
