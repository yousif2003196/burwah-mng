import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;

/// تبويبات المشرف المالي من السيرفر (`FinanceInsightsController`):
/// سجل النشاط، النسب والعمولات، التحويلات، والمطابقة البنكية.

String _when(DateTime? at, {bool time = true}) {
  if (at == null) return '';
  final l = at.toLocal();
  final d = '${l.year}/${l.month}/${l.day}';
  return time ? '$d ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}' : d;
}

/// حالة تحميل مشتركة لتبويب بيقرا endpoint واحد.
abstract class _LiveTabState<T extends StatefulWidget> extends State<T> with AutomaticKeepAliveClientMixin<T> {
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  String get path;
  Map<String, Object?> get query;

  OpsApi get api => sl<OpsApi>();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await api.get(path, query: query)));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        error = f.message;
        loading = false;
      }),
      (d) => setState(() {
        data = d;
        loading = false;
      }),
    );
  }

  /// الهيكل: فلاتر فوق، وبعدين المحتوى أو التحميل أو الخطأ.
  Widget frame(List<Widget> header, List<Widget> Function(Map<String, dynamic> d) body) {
    final d = data;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, kOpsBottomGap),
        children: [
          ...header,
          if (loading && d == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (d == null)
            OpsErrorView(message: error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: load)
          else ...[
            if (error != null) OpsNote(error!, tone: OpsTone.danger),
            ...body(d),
          ],
        ],
      ),
    );
  }

  Widget amountRow(String label, double amount, {int? count, bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
            child: Text(count == null ? label : '$label ($count)',
                style: TextStyle(fontSize: 13, color: AppColors.ink, fontWeight: bold ? FontWeight.w900 : FontWeight.w600)),
          ),
          Text(platformMoney(amount),
              style: TextStyle(fontWeight: FontWeight.w800, color: color ?? (amount >= 0 ? AppColors.successDark : AppColors.dangerDark))),
        ]),
      );
}

// ═══════════════════════════ 1) سجل النشاط ═══════════════════════════

class FinanceActivityTab extends StatefulWidget {
  const FinanceActivityTab({super.key});

  @override
  State<FinanceActivityTab> createState() => _FinanceActivityTabState();
}

class _FinanceActivityTabState extends _LiveTabState<FinanceActivityTab> {
  static const _types = ['all', 'withdrawals', 'topups', 'decisions', 'custody', 'expenses'];
  static const _periods = ['7d', '30d', '90d'];

  int _type = 0;
  int _period = 1;
  bool _mine = false;
  final _items = <Map<String, dynamic>>[];
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;

  @override
  String get path => 'api/FinancialSupervisor/activity';

  @override
  Map<String, Object?> get query => {
        'scope': _mine ? 'mine' : 'all',
        'type': _types[_type],
        'period': _periods[_period],
        'page': 1,
      };

  @override
  Future<void> load() async {
    await super.load();
    if (!mounted || data == null) return;
    setState(() {
      _items
        ..clear()
        ..addAll(data!.objs('items'));
      _page = 1;
      _hasMore = data!.flag('hasMore');
    });
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    final r = await OpsApi.guard(() async => asJson(await api.get(path, query: {...query, 'page': _page + 1})));
    if (!mounted) return;
    r.fold((_) => setState(() => _loadingMore = false), (d) {
      setState(() {
        _items.addAll(d.objs('items'));
        _page++;
        _hasMore = d.flag('hasMore');
        _loadingMore = false;
      });
    });
  }

  (IconData, Color) _look(String type) => switch (type) {
        'withdrawal_paid' => (Icons.north_east, AppColors.dangerDark),
        'topup_approved' || 'custody_confirmed' => (Icons.south_west, AppColors.successDark),
        'decision_executed' => (Icons.gavel_outlined, AppColors.infoDark),
        'expense' => (Icons.receipt_long_outlined, AppColors.warningDark),
        _ => (Icons.block, AppColors.textMuted),
      };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
        return false;
      },
      child: frame([
        OpsSegmented(
          labels: [tr(context, 'كل المالية', 'All finance'), tr(context, 'قراراتي أنا', 'Mine')],
          index: _mine ? 1 : 0,
          onChanged: (i) {
            setState(() => _mine = i == 1);
            load();
          },
        ),
        OpsChips(chips: [
          for (var i = 0; i < _types.length; i++)
            OpsChipData(
              [
                tr(context, 'الكل', 'All'),
                tr(context, 'سحوبات', 'Withdrawals'),
                tr(context, 'شحن', 'Top-ups'),
                tr(context, 'قرارات', 'Decisions'),
                tr(context, 'عهدة', 'Custody'),
                tr(context, 'مصروفات', 'Expenses'),
              ][i],
              selected: _type == i,
              onTap: () {
                setState(() => _type = i);
                load();
              },
            ),
        ]),
        OpsSegmented(
          labels: [tr(context, '7 أيام', '7 days'), tr(context, '30 يوم', '30 days'), tr(context, '90 يوم', '90 days')],
          index: _period,
          onChanged: (i) {
            setState(() => _period = i);
            load();
          },
        ),
      ], (d) => [
            if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش قرارات في الفترة دي', 'Nothing in this period'), icon: Icons.history)
            else
              for (final a in _items)
                OpsCard(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(_look(a.str('type')).$1, color: _look(a.str('type')).$2, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.ink)),
                        if (a.str('userName').isNotEmpty) Text(a.str('userName'), style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
                        if (a.str('detail').isNotEmpty) Text(a.str('detail'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(
                          [
                            _when(a.date('at')),
                            if (a.str('reference').isNotEmpty) '${tr(context, 'رقم', 'Ref')} ${a.str('reference')}',
                            if (a.str('reviewerName').isNotEmpty) tr(context, 'بواسطة ${a.str('reviewerName')}', 'by ${a.str('reviewerName')}'),
                          ].join(' · '),
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ]),
                    ),
                    Text(platformMoney(a.dbl('amount')), style: TextStyle(fontWeight: FontWeight.w900, color: _look(a.str('type')).$2)),
                  ]),
                ),
            if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ]),
    );
  }
}

// ═══════════════════════════ 2) النسب والعمولات ═══════════════════════════

class FinanceCommissionsTab extends StatefulWidget {
  const FinanceCommissionsTab({super.key});

  @override
  State<FinanceCommissionsTab> createState() => _FinanceCommissionsTabState();
}

class _FinanceCommissionsTabState extends _LiveTabState<FinanceCommissionsTab> {
  static const _periods = ['today', '7d', 'month', '90d'];
  int _period = 2;

  @override
  String get path => 'api/FinancialSupervisor/commissions';

  @override
  Map<String, Object?> get query => {'period': _periods[_period]};

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return frame([
      OpsSegmented(
        labels: [tr(context, 'النهارده', 'Today'), tr(context, '7 أيام', '7 days'), tr(context, 'الشهر', 'Month'), tr(context, '90 يوم', '90 days')],
        index: _period,
        onChanged: (i) {
          setState(() => _period = i);
          load();
        },
      ),
      OpsNote(tr(context, 'النسب دي بيحددها الأدمن العام والمدير التنفيذي ومشرف التجار؛ هنا للمتابعة بس، وإيراد كل نسبة من محفظة التطبيق.',
          'Rates are set by the admin, executive and merchants supervisor; shown here with the revenue each one brought in.')),
    ], (d) => [
          for (final r in d.objs('rates'))
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.str('title'), style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink))),
                  OpsBadge(r.str('value'), tone: OpsTone.info),
                ]),
                if (r.str('note').trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(r.str('note'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                Text(tr(context, 'بيحددها: ${r.str('owner')}', 'Set by: ${r.str('owner')}'),
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                const SizedBox(height: 6),
                amountRow(tr(context, 'دخلت محفظة التطبيق', 'Brought in'), r.obj('revenue').dbl('amount'), count: r.obj('revenue').integer('count')),
              ]),
            ),
          if (d.objs('serviceSubCategories').isNotEmpty) ...[
            OpsSectionTitle(tr(context, 'نسب خاصة لأقسام الخدمات', 'Per service category')),
            OpsCard(
              child: Column(children: [
                for (final s in d.objs('serviceSubCategories'))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(child: Text(s.str('name'), style: TextStyle(fontSize: 13, color: AppColors.ink))),
                      Text('${s.dbl('percent').toStringAsFixed(s.dbl('percent') % 1 == 0 ? 0 : 2)}%',
                          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    ]),
                  ),
              ]),
            ),
          ],
          if (d.objs('codGovernorates').isNotEmpty) ...[
            OpsSectionTitle(tr(context, 'رسوم الدفع عند الاستلام حسب المحافظة', 'Cash-on-delivery by governorate')),
            OpsCard(
              child: Column(children: [
                for (final g in d.objs('codGovernorates'))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(child: Text(g.str('name'), style: TextStyle(fontSize: 13, color: AppColors.ink))),
                      Text('${g.dbl('percent').toStringAsFixed(g.dbl('percent') % 1 == 0 ? 0 : 2)}%',
                          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    ]),
                  ),
              ]),
            ),
          ],
          OpsSectionTitle(tr(context, 'كل إيرادات التطبيق في الفترة', 'All platform revenue')),
          OpsCard(
            child: Column(children: [
              if (d.objs('revenue').isEmpty)
                Text(tr(context, 'مفيش حركات', 'No entries'), style: TextStyle(color: AppColors.textMuted))
              else
                for (final k in d.objs('revenue'))
                  amountRow(isArabic(context) ? k.str('label') : k.str('labelEn', k.str('label')), k.dbl('amount'), count: k.integer('count')),
              const Divider(),
              amountRow(tr(context, 'الصافي', 'Net'), d.dbl('total'), bold: true),
            ]),
          ),
        ]);
  }
}

// ═══════════════════════════ 3) التحويلات ═══════════════════════════

class FinanceTransfersTab extends StatefulWidget {
  const FinanceTransfersTab({super.key});

  @override
  State<FinanceTransfersTab> createState() => _FinanceTransfersTabState();
}

class _FinanceTransfersTabState extends _LiveTabState<FinanceTransfersTab> {
  static const _dirs = ['all', 'out', 'in'];
  static const _periods = ['7d', '30d', '90d'];
  int _dir = 0;
  int _period = 1;
  String _search = '';
  Timer? _debounce;

  @override
  String get path => 'api/FinancialSupervisor/transfers';

  @override
  Map<String, Object?> get query => {
        'direction': _dirs[_dir],
        'period': _periods[_period],
        if (_search.isNotEmpty) 'search': _search,
      };

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return frame([
      OpsSearchField(
        hint: tr(context, 'رقم التحويل أو العملية، الاسم، أو جهة الاستلام', 'Reference, name or destination'),
        onChanged: (v) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 450), () {
            _search = v.trim();
            load();
          });
        },
      ),
      const SizedBox(height: 10),
      OpsSegmented(
        labels: [tr(context, 'الكل', 'All'), tr(context, 'خارج', 'Out'), tr(context, 'داخل', 'In')],
        index: _dir,
        onChanged: (i) {
          setState(() => _dir = i);
          load();
        },
      ),
      OpsSegmented(
        labels: [tr(context, '7 أيام', '7 days'), tr(context, '30 يوم', '30 days'), tr(context, '90 يوم', '90 days')],
        index: _period,
        onChanged: (i) {
          setState(() => _period = i);
          load();
        },
      ),
    ], (d) => [
          OpsStatsRow(tiles: [
            OpsStatTile(value: platformMoney(d.dbl('totalOut')), label: tr(context, 'خرج (تحويلات)', 'Out'), color: AppColors.dangerDark),
            OpsStatTile(value: platformMoney(d.dbl('totalIn')), label: tr(context, 'دخل (عهدة + شحن)', 'In'), color: AppColors.successDark),
          ]),
          const SizedBox(height: 8),
          if (d.objs('byMethod').isNotEmpty)
            OpsCard(
              child: Column(children: [
                for (final m in d.objs('byMethod'))
                  amountRow('${m.str('direction') == 'out' ? tr(context, 'خارج', 'Out') : tr(context, 'داخل', 'In')} · ${m.str('method')}',
                      m.str('direction') == 'out' ? -m.dbl('amount') : m.dbl('amount'),
                      count: m.integer('count')),
              ]),
            ),
          if (d.objs('items').isEmpty)
            OpsEmpty(text: tr(context, 'مفيش تحويلات', 'No transfers'), icon: Icons.swap_vert)
          else
            for (final t in d.objs('items'))
              OpsCard(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(t.str('direction') == 'out' ? Icons.north_east : Icons.south_west,
                      color: t.str('direction') == 'out' ? AppColors.dangerDark : AppColors.successDark, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t.str('title')} · ${t.str('method')}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink)),
                      Text([t.str('party'), t.str('destination')].where((x) => x.isNotEmpty).join(' → '),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      Text(
                        [
                          _when(t.date('at')),
                          t.str('reference').isEmpty ? tr(context, 'من غير رقم', 'No reference') : '${tr(context, 'رقم', 'Ref')} ${t.str('reference')}',
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 11,
                          color: t.str('reference').isEmpty ? AppColors.warningDark : AppColors.textMuted,
                          fontWeight: t.str('reference').isEmpty ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ]),
                  ),
                  Text(platformMoney(t.dbl('amount')),
                      style: TextStyle(fontWeight: FontWeight.w900, color: t.str('direction') == 'out' ? AppColors.dangerDark : AppColors.successDark)),
                ]),
              ),
        ]);
  }
}

// ═══════════════════════════ 4) المطابقة البنكية ═══════════════════════════

class FinanceReconciliationTab extends StatefulWidget {
  const FinanceReconciliationTab({super.key});

  @override
  State<FinanceReconciliationTab> createState() => _FinanceReconciliationTabState();
}

class _FinanceReconciliationTabState extends _LiveTabState<FinanceReconciliationTab> {
  static const _periods = ['7d', '30d', '90d'];
  int _period = 1;
  String? _open;

  @override
  String get path => 'api/FinancialSupervisor/reconciliation';

  @override
  Map<String, Object?> get query => {'period': _periods[_period]};

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return frame([
      OpsSegmented(
        labels: [tr(context, '7 أيام', '7 days'), tr(context, '30 يوم', '30 days'), tr(context, '90 يوم', '90 days')],
        index: _period,
        onChanged: (i) {
          setState(() => _period = i);
          load();
        },
      ),
      OpsNote(tr(context, 'قارن كل يوم بكشف البنك والمحافظ: اللي خرج هو التحويلات اللي اتنفذت، واللي دخل هو العهدة اللي اتأكدت والشحن اللي اتقبل.',
          'Compare each day with the bank and wallet statements.')),
    ], (d) {
      final issues = d.objs('issues');
      return [
        OpsStatsRow(tiles: [
          OpsStatTile(value: platformMoney(d.dbl('totalOut')), label: tr(context, 'المفروض خرج', 'Expected out'), color: AppColors.dangerDark),
          OpsStatTile(value: platformMoney(d.dbl('totalIn')), label: tr(context, 'المفروض دخل', 'Expected in'), color: AppColors.successDark),
          OpsStatTile(
            value: '${issues.length}',
            label: tr(context, 'محتاج مراجعة', 'To check'),
            color: issues.isEmpty ? AppColors.successDark : AppColors.dangerDark,
          ),
        ]),
        const SizedBox(height: 8),
        OpsSectionTitle(tr(context, 'محتاج مراجعة', 'Needs checking')),
        if (issues.isEmpty)
          OpsNote(tr(context, 'كل التحويلات ليها أرقام ومفيش أرقام متكررة.', 'Every transfer has a unique reference.'), tone: OpsTone.success)
        else
          for (final i in issues)
            OpsCard(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              borderColor: i.str('severity') == 'danger' ? AppColors.dangerBorder : AppColors.warningBorder,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.warning_amber_rounded, color: i.str('severity') == 'danger' ? AppColors.dangerDark : AppColors.warningDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    Text(i.str('detail'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
            ),
        OpsSectionTitle(tr(context, 'حسب الطريقة', 'By method')),
        OpsCard(
          child: Column(children: [
            if (d.objs('byMethod').isEmpty)
              Text(tr(context, 'مفيش حركات', 'No movements'), style: TextStyle(color: AppColors.textMuted))
            else
              for (final m in d.objs('byMethod'))
                amountRow('${m.str('direction') == 'out' ? tr(context, 'خارج', 'Out') : tr(context, 'داخل', 'In')} · ${m.str('method')}',
                    m.str('direction') == 'out' ? -m.dbl('amount') : m.dbl('amount'),
                    count: m.integer('count')),
          ]),
        ),
        OpsSectionTitle(tr(context, 'يوم بيوم', 'Day by day')),
        for (final day in d.objs('days'))
          OpsCard(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => setState(() => _open = _open == day.str('date') ? null : day.str('date')),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(day.str('date'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
                Text('-${platformMoney(day.dbl('out'))}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.dangerDark)),
                const SizedBox(width: 12),
                Text('+${platformMoney(day.dbl('in'))}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.successDark)),
              ]),
              Text(tr(context, '${day.integer('outCount')} تحويل خارج · ${day.integer('inCount')} داخل', '${day.integer('outCount')} out · ${day.integer('inCount')} in'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
              if (_open == day.str('date')) ...[
                const Divider(),
                for (final m in day.objs('byMethod'))
                  amountRow('${m.str('direction') == 'out' ? tr(context, 'خارج', 'Out') : tr(context, 'داخل', 'In')} · ${m.str('method')}',
                      m.str('direction') == 'out' ? -m.dbl('amount') : m.dbl('amount'),
                      count: m.integer('count')),
              ],
            ]),
          ),
      ];
    });
  }
}
