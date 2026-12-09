import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_settlements_screen.dart' show SettlementFormScreen;

/// طلبات توصيل عدّت ساعتين ومحدش من المناديب قبلها (`api/StaleCourierOrders`).
///
/// نفس الشاشة لمشرف المناديب ومدير الحركة والمدير التنفيذي (السيرفر بيعرف الدور من الحساب):
/// - مشرف المناديب: يسند لمندوب، يرجّع الطلب للمناديب، يلغيه، يسجّل تواصله مع الراسل والمرسول إليه،
///   ولو فيه فلوس ومفيش حل يصعّده لمدير الحركة.
/// - مدير الحركة: نفس القرارات (من غير إسناد) أو يرفعه للمدير التنفيذي. لو اتأخر 6 ساعات بيطلع لوحده.
/// - المدير التنفيذي: يقرر، ويقدر يبعت طلب تسوية للمشرف المالي.
class StaleOrdersScreen extends StatefulWidget {
  const StaleOrdersScreen({super.key});

  @override
  State<StaleOrdersScreen> createState() => _StaleOrdersScreenState();
}

class _StaleOrdersScreenState extends State<StaleOrdersScreen> {
  static const _base = 'api/StaleCourierOrders';
  OpsApi get _api => sl<OpsApi>();

  bool _all = false;
  bool _loading = true;
  String? _error;
  int _mine = 0;
  String _viewer = 'couriers';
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
        _viewer = data.str('viewer', 'couriers');
        _items = data.objs('items');
      }),
    );
  }

  Future<void> _post(int id, String action, String text) async {
    setState(() => _busy.add(id));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/$id/$action', {'text': text}));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done) _load();
  }

  /// شيت نص واحد (سبب / ملاحظة) وبيرجّع النص أو null.
  Future<String?> _ask({
    required String title,
    required String subtitle,
    required String label,
    required String hint,
    required String confirm,
    IconData icon = Icons.edit_note,
    OpsTone tone = OpsTone.info,
    OpsButtonKind kind = OpsButtonKind.primary,
    String? note,
    List<String> presets = const [],
  }) async {
    final controller = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => OpsSheetBody(
          title: title,
          subtitle: subtitle,
          icon: icon,
          iconTone: tone,
          children: [
            if (note != null) OpsNote(note, tone: tone),
            if (presets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setSheet(() => controller.text = p),
                    ),
                ]),
              ),
            OpsField(label: label, controller: controller, hint: hint, maxLines: 4, onChanged: (_) => setSheet(() {})),
          ],
          actions: [
            OpsButton(
              label: confirm,
              icon: Icons.send_rounded,
              kind: kind,
              onPressed: controller.text.trim().length < 3 ? null : () => Navigator.pop(sheet, true),
            ),
            OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
          ],
        ),
      ),
    );
    final text = controller.text.trim();
    return ok == true ? text : null;
  }

  Future<void> _note(_Json d) async {
    final id = d.integer('orderId');
    final text = await _ask(
      title: tr(context, 'سجّل تواصل · طلب #$id', 'Log contact · order #$id'),
      subtitle: tr(context, 'اكتب كلمت مين واتفقتوا على إيه', 'Who you called and what was agreed'),
      label: tr(context, 'اللي حصل', 'What happened'),
      hint: tr(context, 'مثلاً: كلمت العميل ووافق يستنى ساعة', 'e.g. the customer agreed to wait'),
      confirm: tr(context, 'سجّل', 'Save'),
      icon: Icons.phone_in_talk_outlined,
      presets: const ['كلمت العميل ومردّش', 'كلمت المحل والطلب جاهز', 'العميل وافق يستنى', 'العميل عايز يلغي'],
    );
    if (text != null && mounted) _post(id, 'note', text);
  }

  Future<void> _reoffer(_Json d) async {
    final id = d.integer('orderId');
    final text = await _ask(
      title: tr(context, 'رجّع الطلب #$id للمناديب', 'Back to couriers · #$id'),
      subtitle: tr(context, 'هيظهر للمناديب ساعتين كمان', 'Shown to couriers for 2 more hours'),
      label: tr(context, 'السبب', 'Reason'),
      hint: tr(context, 'مثلاً: العميل وافق يستنى', 'e.g. the customer agreed to wait'),
      confirm: tr(context, 'رجّعه للمناديب', 'Send back'),
      icon: Icons.replay_rounded,
      presets: const ['العميل وافق يستنى', 'المحل أكّد إن الطلب جاهز', 'وقت زحمة ومفيش مناديب فاضية'],
    );
    if (text != null && mounted) _post(id, 'reoffer', text);
  }

  Future<void> _cancel(_Json d) async {
    final id = d.integer('orderId');
    final money = d.flag('moneyInvolved');
    final text = await _ask(
      title: tr(context, 'إلغاء الطلب #$id', 'Cancel order #$id'),
      subtitle: tr(context, 'العميل والمحل هيتبلّغوا', 'The customer and store are told'),
      label: tr(context, 'سبب الإلغاء', 'Reason'),
      hint: tr(context, 'مثلاً: العميل طلب يلغي بعد التأخير', 'e.g. the customer asked to cancel'),
      confirm: money ? tr(context, 'ابعت للمالية', 'Send to finance') : tr(context, 'الغي الطلب', 'Cancel order'),
      icon: Icons.cancel_outlined,
      tone: OpsTone.danger,
      kind: OpsButtonKind.danger,
      note: money
          ? tr(context, 'العميل دافع ${_egp(d.dbl('paidOnline'))}. الإلغاء والاسترداد هيروحوا للمشرف المالي يراجعهم ويبعتهم للأدمن، والطلب بيفضل مفتوح لحد ما يتنفذوا.',
              'The customer paid. Cancel & refund go to finance and then the admin.')
          : tr(context, 'مفيش فلوس اتدفعت، فالطلب هيتلغي على طول.', 'Nothing was paid, so it is cancelled now.'),
      presets: const ['العميل طلب يلغي بعد التأخير', 'مفيش مناديب في المنطقة', 'المحل مش هيقدر يجهز الطلب'],
    );
    if (text != null && mounted) _post(id, 'cancel', text);
  }

  Future<void> _escalate(_Json d) async {
    final id = d.integer('orderId');
    final toBoss = _viewer == 'manager';
    final text = await _ask(
      title: toBoss ? tr(context, 'صعّد للمدير التنفيذي', 'Escalate to executive') : tr(context, 'صعّد لمدير الحركة', 'Escalate to traffic manager'),
      subtitle: tr(context, 'طلب #$id', 'Order #$id'),
      label: tr(context, 'اللي عملته وليه محتاج تصعيد', 'What you did and why'),
      hint: tr(context, 'مثلاً: العميل دافع ومش عايز يلغي ومفيش مندوب قريب', 'e.g. paid, refuses to cancel, no courier near'),
      confirm: tr(context, 'صعّد', 'Escalate'),
      icon: Icons.trending_up,
      tone: OpsTone.warning,
      kind: OpsButtonKind.warning,
      note: toBoss
          ? null
          : tr(context, 'لو مدير الحركة متصرفش خلال 6 ساعات، التصعيد بيطلع للمدير التنفيذي لوحده.',
              'If the traffic manager does not act within 6 hours it goes to the executive.'),
    );
    if (text != null && mounted) _post(id, 'escalate', text);
  }

  Future<void> _assign(_Json d) async {
    final id = d.integer('orderId');
    final result = await OpsApi.guard(() async => asJsonList(await _api.get('api/CouriersSupervisor/assign/orders/$id/couriers')));
    if (!mounted) return;
    final couriers = result.fold((f) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
      return null;
    }, (list) => list);
    if (couriers == null) return;
    final picked = await showOpsSheet<int>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'اسند الطلب #$id', 'Assign order #$id'),
        subtitle: tr(sheet, 'المناديب من الأقرب للأبعد. المندوب عنده 7 دقايق يقبل.', 'Nearest first. The courier has 7 minutes.'),
        icon: Icons.two_wheeler,
        children: [
          if (couriers.isEmpty) OpsEmpty(text: tr(sheet, 'مفيش مناديب متاحين', 'No couriers available'), icon: Icons.two_wheeler),
          for (final c in couriers)
            OpsCard(
              onTap: c.str('state') == 'busy' || c.flag('atCashLimit') && d.flag('cash') ? null : () => Navigator.pop(sheet, c.integer('id')),
              child: Row(children: [
                OpsAvatar(name: c.str('name'), image: c.strOrNull('image'), size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                    Text(
                      [
                        if (c.dblOrNull('distanceKm') != null) tr(sheet, '${c.dbl('distanceKm').toStringAsFixed(1)} كم', '${c.dbl('distanceKm').toStringAsFixed(1)} km'),
                        c.flag('online') ? tr(sheet, 'متصل', 'Online') : tr(sheet, 'غير متصل', 'Offline'),
                        if (!c.flag('inZone')) tr(sheet, 'برا نطاقه', 'Out of zone'),
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ]),
                ),
                if (c.str('state') == 'busy') OpsBadge(tr(sheet, 'معاه طلب', 'Busy'), tone: OpsTone.warning),
                if (c.flag('atCashLimit')) OpsBadge(tr(sheet, 'وصل حد العهدة', 'Cash limit'), tone: OpsTone.danger),
              ]),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _busy.add(id));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('api/CouriersSupervisor/assign/orders/$id', {'courierId': picked}));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done) _load();
  }

  Future<void> _history(_Json d) async {
    final id = d.integer('orderId');
    final result = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/$id/history')));
    if (!mounted) return;
    final rows = result.fold((_) => const <_Json>[], (l) => l);
    await showOpsSheet<void>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'سجل متابعة الطلب #$id', 'Follow-up log · #$id'),
        icon: Icons.history,
        children: [
          if (rows.isEmpty) OpsEmpty(text: tr(sheet, 'مفيش متابعة لسه', 'Nothing yet'), icon: Icons.history),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.str('subject'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink, fontSize: 13)),
                if (r.str('details').isNotEmpty) Text(r.str('details'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                Text(
                  [if (r.str('by').isNotEmpty) r.str('by'), '${dateOf(r.date('at'))} ${timeOf(r.date('at'))}'].join(' · '),
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اتنسخ $text', 'Copied $text'))));
  }

  @override
  Widget build(BuildContext context) {
    final note = switch (_viewer) {
      'manager' => tr(context,
          'دي طلبات مشرفين المناديب بتوعك اللي محدش قبلها بعد ساعتين. اللي اتصعّد لك عندك 6 ساعات تقرر فيه، بعدها بيطلع للمدير التنفيذي.',
          "Your couriers supervisors' orders nobody took in 2 hours. Escalations reach the executive after 6 hours."),
      'boss' => tr(context,
          'طلبات عدّت ساعتين من غير مندوب: اللي في أماكن مفيهاش مشرف مناديب، واللي اتصعّدت لك. تقدر تسند أو تلغي أو تبعت طلب تسوية للمشرف المالي.',
          'Orders nobody took in 2 hours that reached you. Assign, cancel or send a settlement to finance.'),
      _ => tr(context,
          'الطلب بيظهر للمناديب ساعتين بس. لو محدش قبله بيوصلك هنا: اسنده لمندوب، أو اتواصل مع المحل والعميل. لو فيه فلوس ومفيش حل صعّده لمدير الحركة.',
          'Orders show to couriers for 2 hours, then come here. Assign, contact both sides, or escalate if money is involved.'),
    };
    return OpsPage(
      title: tr(context, 'طلبات محدش قبلها', 'Orders nobody took'),
      subtitle: tr(context, 'عدّت ساعتين من غير مندوب', 'No courier after 2 hours'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(note),
            OpsChips(chips: [
              OpsChipData(tr(context, 'محتاج قراري', 'Needs my decision'), selected: !_all, count: _mine, onTap: () {
                if (!_all) return;
                setState(() => _all = false);
                _load();
              }),
              OpsChipData(tr(context, 'كل اللي في نطاقي', 'All in my area'), selected: _all, onTap: () {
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
              OpsEmpty(text: tr(context, 'مفيش طلبات متأخرة 👌', 'No stale orders'), icon: Icons.task_alt_rounded)
            else
              for (final d in _items) _card(d),
          ],
        ),
      ),
    );
  }

  Widget _party(String label, _Json p) {
    final phone = p.str('phone');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Expanded(
          child: Text(
            [label, p.str('name'), if (phone.isNotEmpty) phone].join(' · '),
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ),
        if (phone.isNotEmpty)
          InkWell(
            onTap: () => _copy(phone),
            child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.copy, size: 16, color: AppColors.info)),
          ),
      ]),
    );
  }

  Widget _card(_Json d) {
    final id = d.integer('orderId');
    final stage = d.str('stage');
    final busy = _busy.contains(id);
    final canAct = d.flag('canAct');
    final esc = d.objOrNull('escalation');
    final last = d.objOrNull('lastAction');
    final deadline = esc?.date('managerDeadline');
    final left = deadline?.difference(DateTime.now());
    return OpsCard(
      borderColor: stage == 'boss' ? AppColors.dangerBorder : stage == 'manager' ? AppColors.warningBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'طلب #$id · ${money(d.dbl('total'))}', 'Order #$id · ${money(d.dbl('total'))}'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
          ),
          OpsBadge(
            d.flag('cancelPending') ? tr(context, 'الإلغاء عند المالية', 'Cancel at finance') : d.str('stageLabel'),
            tone: d.flag('cancelPending')
                ? OpsTone.info
                : stage == 'boss'
                    ? OpsTone.danger
                    : stage == 'manager'
                        ? OpsTone.warning
                        : OpsTone.neutral,
          ),
        ]),
        _party(tr(context, 'المرسول إليه (العميل)', 'Receiver (customer)'), d.obj('receiver')),
        for (final s in d.objs('senders')) _party(tr(context, 'الراسل (المحل)', 'Sender (store)'), s),
        if (d.str('dropoffAddress').isNotEmpty)
          Text(tr(context, 'العنوان: ${d.str('dropoffAddress')}', 'Address: ${d.str('dropoffAddress')}'),
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(
            d.flag('cash')
                ? (d.dbl('paidOnline') > 0
                    ? tr(context, 'كاش · مدفوع مقدم ${money(d.dbl('paidOnline'))}', 'Cash · ${money(d.dbl('paidOnline'))} prepaid')
                    : tr(context, 'كاش عند الاستلام', 'Cash on delivery'))
                : tr(context, 'مدفوع إلكتروني', 'Paid online'),
            icon: Icons.payments_outlined,
            tone: d.flag('moneyInvolved') ? OpsTone.warning : OpsTone.neutral,
          ),
          OpsBadge(tr(context, 'مستني من ${d.integer('hoursWaiting')} ساعة', 'Waiting ${d.integer('hoursWaiting')}h'),
              icon: Icons.schedule, tone: OpsTone.danger),
          if (d.str('governorate').isNotEmpty) OpsBadge(d.str('governorate'), icon: Icons.place_outlined),
          if (left != null)
            OpsBadge(
              left.isNegative
                  ? tr(context, 'مهلة مدير الحركة خلصت', 'Manager deadline passed')
                  : tr(context, 'مهلة مدير الحركة ${left.inHours} س ${left.inMinutes % 60} د', 'Manager: ${left.inHours}h ${left.inMinutes % 60}m'),
              icon: Icons.timer_outlined,
              tone: OpsTone.warning,
            ),
        ]),
        if (esc != null) ...[
          const SizedBox(height: 8),
          OpsNote(
            [
              tr(context, 'تصعيد من ${esc.str('supervisorName')}: ${esc.str('reason')}', 'Escalated by ${esc.str('supervisorName')}: ${esc.str('reason')}'),
              if (esc.str('forwardedByName').isNotEmpty)
                tr(context, 'اترفع من مدير الحركة ${esc.str('forwardedByName')}', 'Forwarded by ${esc.str('forwardedByName')}'),
            ].join('\n'),
            tone: OpsTone.warning,
            margin: EdgeInsets.zero,
          ),
        ],
        if (last != null) ...[
          const SizedBox(height: 6),
          Text(tr(context, 'آخر متابعة (${last.str('by')}): ${last.str('text')}', 'Last (${last.str('by')}): ${last.str('text')}'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: 10),
        if (canAct) ...[
          OpsButtonRow(children: [
            if (d.flag('canAssign'))
              OpsButton(label: tr(context, 'اسند لمندوب', 'Assign'), icon: Icons.two_wheeler, busy: busy, onPressed: busy ? null : () => _assign(d)),
            OpsButton(
                label: tr(context, 'رجّعه للمناديب', 'Back to couriers'),
                icon: Icons.replay_rounded,
                kind: OpsButtonKind.tonal,
                onPressed: busy ? null : () => _reoffer(d)),
          ]),
          const SizedBox(height: 8),
          OpsButtonRow(children: [
            if (d.flag('canEscalate'))
              OpsButton(
                  label: _viewer == 'manager' ? tr(context, 'للمدير التنفيذي', 'To executive') : tr(context, 'صعّد لمدير الحركة', 'Escalate'),
                  icon: Icons.trending_up,
                  kind: OpsButtonKind.warning,
                  onPressed: busy ? null : () => _escalate(d)),
            if (_viewer == 'boss')
              OpsButton(
                label: tr(context, 'طلب تسوية', 'Settlement'),
                icon: Icons.account_balance_wallet_outlined,
                kind: OpsButtonKind.warning,
                onPressed: () async {
                  final sent = await pushPage<bool>(context, SettlementFormScreen(linkType: 'order', linkId: id));
                  if (sent == true) _load();
                },
              ),
            OpsButton(label: tr(context, 'إلغاء', 'Cancel'), icon: Icons.cancel_outlined, kind: OpsButtonKind.danger, onPressed: busy ? null : () => _cancel(d)),
          ]),
          const SizedBox(height: 8),
        ] else if (!d.flag('cancelPending'))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              tr(context, 'الطلب ${d.str('stageLabel')} دلوقتي.', 'It is with someone else now.'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
        OpsButtonRow(children: [
          OpsButton(label: tr(context, 'سجّل تواصل', 'Log contact'), icon: Icons.phone_in_talk_outlined, kind: OpsButtonKind.outline, onPressed: () => _note(d)),
          OpsButton(label: tr(context, 'سجل المتابعة', 'Log'), icon: Icons.history, kind: OpsButtonKind.outline, onPressed: () => _history(d)),
        ]),
      ]),
    );
  }
}


String _egp(double v) => money(v);

typedef _Json = Map<String, dynamic>;
