import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// موافقات القرارات المالية:
/// - [box] = admin_inbox: الأدمن العام يوافق على طلبات المشرف المالي (أو كذا طلب مرة واحدة)، يرفض، أو يسأل في شات.
/// - admin_sent: طلبات التعديل اللي الأدمن بعتها للمشرف المالي.
/// - fs_mine: قرارات المشرف المالي عند الأدمن، واللي اتوافق عليه بيتنفذ من هنا.
/// - fs_from_admin: طلبات الأدمن، المشرف المالي يوافق ويطبّق أو يناقش.
class FinanceGateScreen extends StatefulWidget {
  const FinanceGateScreen({super.key, required this.box});

  final String box;

  @override
  State<FinanceGateScreen> createState() => _FinanceGateScreenState();
}

class _FinanceGateScreenState extends State<FinanceGateScreen> {
  final _api = FinanceGateApi();
  int _tab = 0;
  String? _category;
  List<Map<String, dynamic>> _items = const [];
  Map<String, dynamic> _counts = const {};
  List<Map<String, dynamic>> _categories = const [];
  String? _error;
  bool _loading = true;

  bool get _adminInbox => widget.box == 'admin_inbox';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() => _api.list(box: widget.box, status: _tab == 0 ? 'open' : 'done', category: _category));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = d.objs('items');
        _counts = d.obj('counts');
        _categories = d.objs('categories');
        _loading = false;
      }),
    );
  }

  String get _title => switch (widget.box) {
        'admin_inbox' => tr(context, 'موافقات المالية', 'Finance approvals'),
        'admin_sent' => tr(context, 'طلباتي للمشرف المالي', 'My requests to finance'),
        'fs_from_admin' => tr(context, 'طلبات تعديل من الأدمن', 'Requests from admin'),
        _ => tr(context, 'قراراتي عند الأدمن', 'My decisions at admin'),
      };

  String get _subtitle => switch (widget.box) {
        'admin_inbox' => tr(context, 'مفيش قرار مالي بيتنفذ غير بموافقتك', 'Nothing runs without your approval'),
        'admin_sent' => tr(context, 'النسب والإعدادات بتتغير لما المشرف المالي يوافق', 'Applied when finance approves'),
        'fs_from_admin' => tr(context, 'وافق وطبّق، أو ناقش الأدمن في شات', 'Approve and apply, or discuss'),
        _ => tr(context, 'اللي اتوافق عليه نفّذه من هنا', 'Run what was approved from here'),
      };

  List<Map<String, dynamic>> get _bulk => _adminInbox && _tab == 0
      ? _items.where((r) => r.flag('canDecide') && r.str('category') == 'withdrawals').toList()
      : const [];

  Future<void> _approveAll() async {
    final ids = [for (final r in _bulk) r.integer('id')];
    final total = _bulk.fold<double>(0, (s, r) => s + (r.dblOrNull('amount') ?? 0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'توافق على ${ids.length} طلب سحب؟', 'Approve ${ids.length} withdrawals?')),
        content: Text(tr(ctx, 'الإجمالي ${platformMoney(total)} ج.م. المشرف المالي هيتبلغ ينفّذهم.', 'Total ${platformMoney(total)} EGP.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(ctx, 'وافق', 'Approve'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await runFinanceCall(context, () => _api.approveMany(ids));
    if (done != null && mounted) _load();
  }

  Future<void> _open(Map<String, dynamic> r) async {
    await pushPage<void>(context, FinanceGateDetailScreen(id: r.integer('id')));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _counts.integer('pending');
    final approved = _counts.integer('approved');
    return OpsPage(
      title: _title,
      subtitle: _subtitle,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSegmented(
              labels: [
                tr(context, 'مفتوحة${pending + approved > 0 ? ' (${pending + approved})' : ''}', 'Open${pending + approved > 0 ? ' (${pending + approved})' : ''}'),
                tr(context, 'اتقفلت', 'Closed'),
              ],
              index: _tab,
              onChanged: (i) {
                setState(() => _tab = i);
                _load();
              },
            ),
            const SizedBox(height: 10),
            if (_categories.isNotEmpty)
              OpsChips(chips: [
                OpsChipData(tr(context, 'الكل', 'All'), selected: _category == null, onTap: () {
                  setState(() => _category = null);
                  _load();
                }),
                for (final c in _categories)
                  OpsChipData(c.str('label'), count: c.integer('count'), selected: _category == c.str('key'), onTap: () {
                    setState(() => _category = c.str('key'));
                    _load();
                  }),
              ]),
            if (_bulk.length > 1)
              OpsCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, '${_bulk.length} طلبات سحب مستنية', '${_bulk.length} withdrawals waiting'),
                      style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
                  const SizedBox(height: 4),
                  Text(tr(context, 'المشرف المالي راجعهم. تقدر توافق عليهم مرة واحدة أو تفتح كل واحد.', 'Reviewed by finance.'),
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  OpsButton(label: tr(context, 'وافق عليهم كلهم', 'Approve all'), kind: OpsButtonKind.primary, onPressed: _approveAll),
                ]),
              ),
            if (_loading && _items.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _items.isEmpty)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش طلبات هنا', 'Nothing here'), icon: Icons.fact_check_outlined)
            else
              for (final r in _items) _GateCard(row: r, onTap: () => _open(r)),
          ],
        ),
      ),
    );
  }
}

OpsTone _tone(String status) => switch (status) {
      'pending' => OpsTone.warning,
      'discussing' => OpsTone.info,
      'approved' => OpsTone.info,
      'executed' => OpsTone.success,
      'rejected' => OpsTone.danger,
      _ => OpsTone.neutral,
    };

class _GateCard extends StatelessWidget {
  const _GateCard({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final lines = r.strs('lines');
    final amount = r.dblOrNull('amount');
    return OpsCard(
      onTap: onTap,
      borderColor: r.flag('canDecide') || r.flag('canExecute') ? AppColors.warning : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(r.str('title'), style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink))),
          OpsBadge(r.str('statusLabel'), tone: _tone(r.str('status'))),
        ]),
        const SizedBox(height: 4),
        if (amount != null) OpsInfo(tr(context, 'المبلغ', 'Amount'), '${platformMoney(amount)} ج.م'),
        OpsInfo(tr(context, 'طلبها', 'By'), '${r.str('requestedRole')} · ${r.str('requestedBy', '-')}'),
        for (final l in lines.take(3))
          Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (r.integer('messages') > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Icon(Icons.chat_bubble_outline, size: 14, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Text(tr(context, '${r.integer('messages')} رسالة', '${r.integer('messages')} messages'),
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ]),
          ),
        if (r.flag('canExecute'))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OpsNote(tr(context, 'اتوافق عليه. افتحه ونفّذه.', 'Approved. Open it to run it.'), tone: OpsTone.success, margin: EdgeInsets.zero),
          ),
      ]),
    );
  }
}

/// تفاصيل طلب مالي: السطور، القرار، الشات، وأزرار الموافقة أو التنفيذ.
class FinanceGateDetailScreen extends StatefulWidget {
  const FinanceGateDetailScreen({super.key, required this.id});

  final int id;

  @override
  State<FinanceGateDetailScreen> createState() => _FinanceGateDetailScreenState();
}

class _FinanceGateDetailScreenState extends State<FinanceGateDetailScreen> {
  final _api = FinanceGateApi();
  final _text = TextEditingController();
  Map<String, dynamic>? _data;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() => _api.details(widget.id));
    if (!mounted) return;
    r.fold((f) => setState(() => _error = f.message), (d) => setState(() {
          _data = d;
          _error = null;
        }));
  }

  Future<void> _run(Future<OpsResult> Function() call) async {
    final done = await runFinanceCall(context, call);
    if (done != null && mounted) await _load();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final r = await OpsApi.guard(() => _api.message(widget.id, text));
    if (!mounted) return;
    setState(() => _sending = false);
    r.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message))),
      (_) {
        _text.clear();
        _load();
      },
    );
  }

  /// التنفيذ: لو طلب صرف سحب بيطلب رقم التحويل الأول.
  Future<void> _execute() async {
    final exec = _data!.obj('exec');
    final overrides = <String, Object?>{};
    if (FinanceGateApi.needsTransferRef(exec)) {
      final ref = await showOpsSheet<String>(context, (_) => _TransferRefSheet(initial: FinanceGateApi.transferRefOf(exec)));
      if (ref == null || !mounted) return;
      overrides['transferRef'] = ref;
    }
    await _run(() => _api.execute(widget.id, overrides: overrides));
  }

  /// المشرف المالي بيوافق على طلب الأدمن، والتعديل بيتطبق على طول.
  Future<void> _approveAndApply() async {
    final ok = await runFinanceCall(context, () => _api.approve(widget.id));
    if (ok == null || !mounted) return;
    await _run(() => _api.execute(widget.id));
  }

  Future<void> _reject() async {
    final note = await showReasonSheet(
      context,
      title: tr(context, 'سبب الرفض', 'Reject reason'),
      presets: [
        tr(context, 'المبلغ مش مظبوط', 'Wrong amount'),
        tr(context, 'محتاج مستند', 'Needs a document'),
        tr(context, 'مش وقته', 'Not now'),
      ],
    );
    if (note == null || !mounted) return;
    await _run(() => _api.reject(widget.id, note));
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final r = d?.obj('request') ?? const <String, dynamic>{};
    final messages = d?.objs('messages') ?? const <Map<String, dynamic>>[];
    final fromAdmin = r.str('direction') == 'admin_to_fs';
    return OpsPage(
      title: r.str('title', tr(context, 'طلب مالي', 'Finance request')),
      subtitle: r.str('statusLabel'),
      body: d == null
          ? (_error != null
              ? OpsErrorView(message: _error!, onRetry: _load)
              : const Center(child: CircularProgressIndicator()))
          : Column(children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                    children: [
                      OpsCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(r.str('categoryLabel'), style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5))),
                            OpsBadge(r.str('statusLabel'), tone: _tone(r.str('status'))),
                          ]),
                          const SizedBox(height: 6),
                          if (r.dblOrNull('amount') != null) OpsInfo(tr(context, 'المبلغ', 'Amount'), '${platformMoney(r.dbl('amount'))} ج.م'),
                          OpsInfo(tr(context, 'طلبها', 'By'), '${r.str('requestedRole')} · ${r.str('requestedBy', '-')}'),
                          for (final l in r.strs('lines'))
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(l, style: TextStyle(fontSize: 13, color: AppColors.ink)),
                            ),
                          if (r.str('decisionNote').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            OpsNote(tr(context, 'ملاحظة القرار: ${r.str('decisionNote')}', 'Decision note: ${r.str('decisionNote')}'), margin: EdgeInsets.zero),
                          ],
                          if (r.str('executeResult').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            OpsNote(r.str('executeResult'),
                                tone: r.str('status') == 'executed' ? OpsTone.success : OpsTone.danger, margin: EdgeInsets.zero),
                          ],
                        ]),
                      ),
                      if (r.flag('canExecute'))
                        OpsCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            OpsNote(
                              fromAdmin
                                  ? tr(context, 'وافقت عليه، اضغط طبّق عشان يتنفذ.', 'Approved; tap apply to run it.')
                                  : tr(context, 'الأدمن وافق. نفّذ دلوقتي.', 'Admin approved. Run it now.'),
                              tone: OpsTone.success,
                            ),
                            OpsButton(label: fromAdmin ? tr(context, 'طبّق', 'Apply') : tr(context, 'نفّذ', 'Run'), onPressed: _execute),
                          ]),
                        ),
                      if (r.flag('canDecide'))
                        OpsCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (fromAdmin)
                              OpsButton(label: tr(context, 'وافق وطبّق', 'Approve and apply'), onPressed: _approveAndApply)
                            else
                              OpsButtonRow(children: [
                                OpsButton(label: tr(context, 'وافق', 'Approve'), onPressed: () => _run(() => _api.approve(widget.id))),
                                OpsButton(label: tr(context, 'ارفض', 'Reject'), kind: OpsButtonKind.danger, onPressed: _reject),
                              ]),
                            const SizedBox(height: 6),
                            Text(
                              fromAdmin
                                  ? tr(context, 'مش موافق؟ اكتب للأدمن تحت في الشات.', 'Not agreeing? Write to admin below.')
                                  : tr(context, 'عندك سؤال؟ اكتبه تحت والطلب يفضل مستني.', 'Questions? Ask below; it stays pending.'),
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ]),
                        ),
                      if (r.flag('canCancel'))
                        OpsButton(
                          label: tr(context, 'الغي الطلب', 'Cancel request'),
                          kind: OpsButtonKind.outline,
                          onPressed: () => _run(() => _api.cancel(widget.id)),
                        ),
                      OpsSectionTitle(tr(context, 'النقاش', 'Discussion')),
                      if (messages.isEmpty)
                        Text(tr(context, 'مفيش رسايل لسه', 'No messages yet'), style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                      for (final m in messages) _Bubble(m: m),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: tr(context, 'اكتب رسالة', 'Write a message'),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                      tooltip: tr(context, 'ابعت', 'Send'),
                    ),
                  ]),
                ),
              ),
            ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m});

  final Map<String, dynamic> m;

  @override
  Widget build(BuildContext context) {
    final mine = m.flag('mine');
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: mine ? AppColors.ink : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${m.str('role')} · ${m.str('by')}', style: TextStyle(fontSize: 11, color: mine ? Colors.white70 : AppColors.textMuted)),
          Text(m.str('text'), style: TextStyle(fontSize: 13.5, color: mine ? Colors.white : AppColors.ink)),
        ]),
      ),
    );
  }
}

class _TransferRefSheet extends StatefulWidget {
  const _TransferRefSheet({required this.initial});

  final String initial;

  @override
  State<_TransferRefSheet> createState() => _TransferRefSheetState();
}

class _TransferRefSheetState extends State<_TransferRefSheet> {
  late final _ref = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _ref.text.trim().length >= 3;
    return OpsSheetBody(
      title: tr(context, 'رقم التحويل', 'Transfer reference'),
      icon: Icons.receipt_long_outlined,
      children: [
        OpsNote(tr(context, 'حوّل المبلغ الأول، وبعدين اكتب رقم التحويل عشان المطابقة.', 'Send the money, then enter the reference.')),
        OpsField(controller: _ref, label: tr(context, 'رقم التحويل', 'Reference'), onChanged: (_) => setState(() {})),
      ],
      actions: [
        OpsButton(label: tr(context, 'نفّذ', 'Run'), onPressed: ok ? () => Navigator.pop(context, _ref.text.trim()) : null),
      ],
    );
  }
}

/// مدخل الموافقات المالية بعدد اللي مستني: للمشرف المالي ([fs]) أو للأدمن العام.
class FinanceGateTiles extends StatefulWidget {
  const FinanceGateTiles({super.key, required this.fs, this.extra = const []});

  final bool fs;
  final List<Widget> extra;

  @override
  State<FinanceGateTiles> createState() => _FinanceGateTilesState();
}

class _FinanceGateTilesState extends State<FinanceGateTiles> {
  Map<String, dynamic> _c = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() => FinanceGateApi().counts());
    if (!mounted) return;
    r.fold((_) {}, (d) => setState(() => _c = d));
  }

  Future<void> _open(String box) async {
    await pushPage<void>(context, FinanceGateScreen(box: box));
    if (mounted) _load();
  }

  int? _badge(String key) {
    final n = _c.integer(key);
    return n > 0 ? n : null;
  }

  @override
  Widget build(BuildContext context) {
    return OpsCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        if (widget.fs) ...[
          OpsMenuTile(
            icon: Icons.outbox_outlined,
            title: tr(context, 'قراراتي عند الأدمن', 'My decisions at admin'),
            hint: tr(context, 'أي قرار مالي بيستنى الأدمن، واللي اتوافق عليه بتنفّذه من هنا', 'Every decision waits for admin'),
            badge: _badge('fsToExecute'),
            onTap: () => _open('fs_mine'),
          ),
          OpsMenuTile(
            icon: Icons.move_to_inbox_outlined,
            title: tr(context, 'طلبات تعديل من الأدمن', 'Requests from admin'),
            hint: tr(context, 'وافق وطبّق، أو ناقش في شات', 'Approve and apply, or discuss'),
            badge: _badge('fsFromAdmin'),
            onTap: () => _open('fs_from_admin'),
          ),
        ] else ...[
          OpsMenuTile(
            icon: Icons.fact_check_outlined,
            title: tr(context, 'موافقات المالية', 'Finance approvals'),
            hint: tr(context, 'كل قرار مالي من المشرف المالي بيستنى موافقتك', 'Every finance decision waits for you'),
            badge: _badge('adminInbox'),
            onTap: () => _open('admin_inbox'),
          ),
          OpsMenuTile(
            icon: Icons.outbox_outlined,
            title: tr(context, 'طلباتي للمشرف المالي', 'My requests to finance'),
            hint: tr(context, 'أي تعديل في النسب والإعدادات بيروح للمشرف المالي يوافق عليه', 'Changes go to finance to approve'),
            onTap: () => _open('admin_sent'),
          ),
        ],
        ...widget.extra,
      ]),
    );
  }
}
