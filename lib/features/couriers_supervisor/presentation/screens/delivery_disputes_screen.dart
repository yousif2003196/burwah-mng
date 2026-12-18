import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// نزاعات التوصيل («العميل بيقول إن الطلب ما وصلش») لمشرف المناديب ومدير
/// الحركة (نفس الشاشة، كل واحد في محافظته).
///
/// الدور: مشرف المناديب أول 24 ساعة، بعدها مدير الحركة لحد 48 ساعة، وبعدها
/// المدير التنفيذي. مدير الحركة يقدر يحسم كمان وهو عند مشرف المناديب.
/// القرار بيروح للمشرف المالي ينفّذه (صرف أرباح المندوب أو استرداد للعميل).
class DeliveryDisputesScreen extends StatefulWidget {
  const DeliveryDisputesScreen({super.key, this.asManager = false, this.focusOrderId});

  /// The order a notification pointed at: its dispute comes first and is outlined.
  final int? focusOrderId;

  /// مدير الحركة (العنوان والشرح بيختلفوا بس، والسيرفر بيعرف الدور من الحساب).
  final bool asManager;

  @override
  State<DeliveryDisputesScreen> createState() => _DeliveryDisputesScreenState();
}

class _DeliveryDisputesScreenState extends State<DeliveryDisputesScreen> {
  static const _base = 'api/CouriersSupervisor/disputes';
  OpsApi get _api => sl<OpsApi>();

  bool _all = false;
  bool _loading = true;
  String? _error;
  int _mine = 0;
  List<_Json> _items = const [];
  final Set<int> _busy = {};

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
    final result = await OpsApi.guard(() async => asJson(await _api.get(_base, query: {'filter': _all ? 'all' : 'mine'})));
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (data) => setState(() {
        _loading = false;
        _mine = data.integer('mine');
        _items = focusFirst(data.objs('items'), widget.focusOrderId, (d) => d.integer('orderId'));
      }),
    );
  }

  Future<void> _decide(_Json d, bool delivered) async {
    final id = d.integer('orderId');
    final ruling = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: delivered
            ? tr(sheet, 'الطلب #$id اتسلّم', 'Order #$id was delivered')
            : tr(sheet, 'الطلب #$id ما وصلش', 'Order #$id was not delivered'),
        subtitle: delivered
            ? tr(sheet, 'المندوب ياخد أرباحه من الطلب', 'The courier gets the earnings')
            : tr(sheet, 'المندوب ما ياخدش، والعميل يسترد اللي دفعه إلكترونيًا لمحفظته',
                'No earnings for the courier; the customer gets back what they paid online'),
        icon: delivered ? Icons.verified_outlined : Icons.assignment_return_outlined,
        iconTone: delivered ? OpsTone.success : OpsTone.warning,
        children: [
          OpsNote(tr(sheet,
              'القرار بيروح للمشرف المالي ينفّذه، والعميل والمندوب بيتبلّغوا بعد التنفيذ. اكتب اللي اتأكدت منه (مكالمة، صورة، موقع المندوب...).',
              'The decision goes to finance to execute; both sides are told afterwards. Write what you verified.')),
          OpsField(
            label: tr(sheet, 'سبب القرار', 'Reason'),
            controller: ruling,
            hint: tr(sheet, 'مثلاً: كلمت العميل وأكّد إنه استلم من البواب', 'e.g. called the customer, they confirmed'),
            maxLines: 4,
          ),
        ],
        actions: [
          OpsButton(
            label: tr(sheet, 'ابعت القرار', 'Send decision'),
            icon: Icons.send_rounded,
            kind: delivered ? OpsButtonKind.primary : OpsButtonKind.warning,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    final text = ruling.text.trim();
    if (ok != true || !mounted) return;
    setState(() => _busy.add(id));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/$id/resolve', {
            'resolutionType': delivered ? 'pay_captain' : 'not_delivered',
            'ruling': text,
          }));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done) _load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'نزاعات التوصيل', 'Delivery disputes'),
      subtitle: widget.asManager
          ? tr(context, 'نزاعات محافظتك', "Your governorate's disputes")
          : tr(context, 'العملاء اللي بيقولوا الطلب ما وصلش', 'Customers saying the order did not arrive'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(widget.asManager
                ? tr(context,
                    'النزاع بيبدأ عند مشرف المناديب 24 ساعة، ولو محسمهوش بيوصلك لحد 48 ساعة، وبعدها بيطلع للمدير التنفيذي. تقدر تحسم في أي وقت قبل ما يطلع.',
                    'Disputes start with the couriers supervisor for 24h, then come to you until 48h, then go to the executive manager. You can decide any time before that.')
                : tr(context,
                    'عندك 24 ساعة تحسم النزاع من وقت البلاغ، بعدها بيطلع لمدير الحركة.',
                    'You have 24 hours from the report; then it goes to the traffic manager.')),
            OpsChips(chips: [
              OpsChipData(tr(context, 'محتاج قراري', 'Needs my decision'),
                  selected: !_all, count: _mine, onTap: () {
                if (!_all) return;
                setState(() => _all = false);
                _load();
              }),
              OpsChipData(tr(context, 'كل نزاعات المحافظة', 'All in governorate'), selected: _all, onTap: () {
                if (_all) return;
                setState(() => _all = true);
                _load();
              }),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش نزاعات مفتوحة 👌', 'No open disputes'), icon: Icons.task_alt_rounded)
            else
              for (final d in _items) _card(d),
          ],
        ),
      ),
    );
  }

  Widget _card(_Json d) {
    final id = d.integer('orderId');
    final deadline = d.date('deadline');
    final left = deadline?.difference(DateTime.now());
    final canDecide = d.flag('canDecide');
    final waitingFinance = d.flag('awaitingFinance');
    final stage = d.str('stage');
    return OpsCard(
      focused: widget.focusOrderId != null && id == widget.focusOrderId,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'طلب #$id · ${money(d.dbl('total'))}', 'Order #$id · ${money(d.dbl('total'))}'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
          ),
          OpsBadge(
            waitingFinance ? tr(context, 'مستني المالية', 'Awaiting finance') : d.str('stageLabel'),
            tone: waitingFinance
                ? OpsTone.info
                : stage == 'boss'
                    ? OpsTone.danger
                    : stage == 'manager'
                        ? OpsTone.warning
                        : OpsTone.neutral,
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          [
            tr(context, 'العميل: ${d.str('customer')}', 'Customer: ${d.str('customer')}'),
            if (d.str('customerPhone').isNotEmpty) d.str('customerPhone'),
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        Text(
          [
            tr(context, 'المندوب: ${d.str('courier', '—')}', 'Courier: ${d.str('courier', '—')}'),
            if (d.str('courierPhone').isNotEmpty) d.str('courierPhone'),
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        if (d.str('dropoffAddress').isNotEmpty)
          Text(tr(context, 'العنوان: ${d.str('dropoffAddress')}', 'Address: ${d.str('dropoffAddress')}'),
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        if (d.str('note').isNotEmpty) ...[
          const SizedBox(height: 8),
          OpsNote(tr(context, 'كلام العميل: ${d.str('note')}', 'Customer says: ${d.str('note')}'),
              tone: OpsTone.warning, margin: EdgeInsets.zero),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(
            d.flag('cash') ? tr(context, 'كاش', 'Cash') : tr(context, 'مدفوع إلكتروني', 'Paid online'),
            icon: Icons.payments_outlined,
          ),
          OpsBadge(tr(context, 'البلاغ ${ago(context, d.date('reportedAt'))}', 'Reported ${ago(context, d.date('reportedAt'))}'),
              icon: Icons.schedule),
          if (left != null && !waitingFinance)
            OpsBadge(
              left.isNegative
                  ? tr(context, 'المهلة خلصت', 'Deadline passed')
                  : tr(context, 'باقي ${left.inHours} ساعة و${left.inMinutes % 60} دقيقة', '${left.inHours}h ${left.inMinutes % 60}m left'),
              tone: left.inHours < 4 ? OpsTone.danger : OpsTone.warning,
              icon: Icons.timer_outlined,
            ),
        ]),
        if (canDecide) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(
              label: tr(context, 'اتسلّم', 'Delivered'),
              icon: Icons.verified_outlined,
              busy: _busy.contains(id),
              onPressed: () => _decide(d, true),
            ),
            OpsButton(
              label: tr(context, 'ما وصلش', 'Not delivered'),
              icon: Icons.assignment_return_outlined,
              kind: OpsButtonKind.warning,
              busy: _busy.contains(id),
              onPressed: () => _decide(d, false),
            ),
          ]),
        ] else if (!waitingFinance && stage != (widget.asManager ? 'manager' : 'couriers'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              stage == 'boss'
                  ? tr(context, 'المهلة خلصت والنزاع عند المدير التنفيذي.', 'The executive manager has it now.')
                  : tr(context, 'النزاع عند مدير الحركة دلوقتي.', 'The traffic manager has it now.'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
      ]),
    );
  }
}

/// Private: a public name clashed with traffic_manager_api.dart's Json where both are imported.
typedef _Json = Map<String, dynamic>;
