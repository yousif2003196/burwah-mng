import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;

/// حسابات الناس (`GET api/FinancialSupervisor/accounts`): بحث بالاسم أو الموبايل أو الرقم،
/// وفلتر بنوع الحساب، والضغط على حساب بيفتح كشف حسابه.
class FinanceAccountsScreen extends StatefulWidget {
  const FinanceAccountsScreen({super.key});

  @override
  State<FinanceAccountsScreen> createState() => _FinanceAccountsScreenState();
}

class _FinanceAccountsScreenState extends State<FinanceAccountsScreen> {
  static const _kinds = [null, 'merchants', 'couriers', 'customers', 'staff'];

  int _kind = 0;
  bool _recent = false;
  String _search = '';
  Timer? _debounce;
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

  OpsApi get _api => sl<OpsApi>();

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
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() async => await _api.get('api/FinancialSupervisor/accounts', query: {
          if (_search.isNotEmpty) 'search': _search,
          if (_kinds[_kind] != null) 'kind': _kinds[_kind],
          'sort': _recent ? 'recent' : 'balance',
        }));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = [for (final x in (d is List ? d : const [])) if (x is Map) Map<String, dynamic>.from(x)];
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حسابات وكشوف حساب', 'Accounts & statements'),
      subtitle: tr(context, 'رصيد كل حساب وحركاته وعمولاته', 'Balances, entries and commissions'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSearchField(
              hint: tr(context, 'اسم، موبايل، إيميل، أو رقم الحساب', 'Name, phone, email or id'),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 450), () {
                  _search = v.trim();
                  _load();
                });
              },
            ),
            const SizedBox(height: 10),
            OpsChips(chips: [
              for (var i = 0; i < _kinds.length; i++)
                OpsChipData(
                  [
                    tr(context, 'الكل', 'All'),
                    tr(context, 'تجار', 'Merchants'),
                    tr(context, 'مناديب', 'Couriers'),
                    tr(context, 'عملاء ومقدمين', 'Customers'),
                    tr(context, 'مشرفين', 'Staff'),
                  ][i],
                  selected: _kind == i,
                  onTap: () {
                    setState(() => _kind = i);
                    _load();
                  },
                ),
            ]),
            OpsSegmented(
              labels: [tr(context, 'الأكبر رصيدًا', 'Largest balance'), tr(context, 'آخر حركة', 'Most recent')],
              index: _recent ? 1 : 0,
              onChanged: (i) {
                setState(() => _recent = i == 1);
                _load();
              },
            ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش حسابات', 'No accounts'), icon: Icons.person_search_outlined)
            else
              for (final a in _items)
                OpsCard(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => AccountStatementScreen(id: a.integer('id'), name: a.str('name')),
                  )),
                  child: Row(children: [
                    OpsAvatar(name: a.str('name'), size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                        Text(
                          [kindLabel(context, a.str('kind')), '#${a.integer('id')}', if (a.str('phone').isNotEmpty) a.str('phone')].join(' · '),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        if (a.dbl('pendingWithdrawals') > 0)
                          Text(tr(context, 'سحب مستني ${platformMoney(a.dbl('pendingWithdrawals'))}', 'Pending withdrawal ${platformMoney(a.dbl('pendingWithdrawals'))}'),
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.warningDark)),
                      ]),
                    ),
                    Text(platformMoney(a.dbl('balance')),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: a.dbl('balance') < 0 ? AppColors.dangerDark : AppColors.ink,
                        )),
                  ]),
                ),
          ],
        ),
      ),
    );
  }
}

String kindLabel(BuildContext context, String kind) => switch (kind) {
      'merchants' => tr(context, 'تاجر', 'Merchant'),
      'couriers' => tr(context, 'مندوب', 'Courier'),
      'staff' => tr(context, 'مشرف', 'Staff'),
      _ => tr(context, 'عميل', 'Customer'),
    };

/// كشف حساب (`GET api/FinancialSupervisor/accounts/{id}/statement`): رصيد أول وآخر المدة، كل حركة
/// برصيدها بعدها، إجمالي كل نوع، اللي التطبيق خده من الحساب، والسحوبات.
class AccountStatementScreen extends StatefulWidget {
  const AccountStatementScreen({super.key, required this.id, this.name = ''});

  final int id;
  final String name;

  @override
  State<AccountStatementScreen> createState() => _AccountStatementScreenState();
}

class _AccountStatementScreenState extends State<AccountStatementScreen> {
  static const _periods = ['month', '30d', '90d', 'all'];

  int _period = 1;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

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
    final r = await OpsApi.guard(() async => asJson(await sl<OpsApi>()
        .get('api/FinancialSupervisor/accounts/${widget.id}/statement', query: {'period': _periods[_period]})));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _data = d;
        _loading = false;
      }),
    );
  }

  String _when(DateTime? at) {
    if (at == null) return '';
    final l = at.toLocal();
    return '${l.year}/${l.month}/${l.day} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final account = d?.obj('account') ?? const <String, dynamic>{};
    final platform = d?.obj('platform') ?? const <String, dynamic>{};
    return OpsPage(
      title: tr(context, 'كشف حساب', 'Statement'),
      subtitle: account.str('name', widget.name),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSegmented(
              labels: [
                tr(context, 'الشهر', 'Month'),
                tr(context, '30 يوم', '30d'),
                tr(context, '90 يوم', '90d'),
                tr(context, 'الكل', 'All'),
              ],
              index: _period,
              onChanged: (i) {
                setState(() => _period = i);
                _load();
              },
            ),
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              OpsErrorView(message: _error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: _load)
            else ...[
              OpsCard(
                dark: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    [kindLabel(context, account.str('kind')), '#${account.integer('id')}', account.str('phone')]
                        .where((x) => x.isNotEmpty)
                        .join(' · '),
                    style: TextStyle(color: onDarkMuted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text('${platformMoney(d.dbl('closing'))} ${tr(context, 'ج.م', 'EGP')}',
                      style: TextStyle(color: onDark, fontSize: 24, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(
                    tr(context,
                        'أول المدة ${platformMoney(d.dbl('opening'))} · داخل ${platformMoney(d.dbl('totalIn'))} · خارج ${platformMoney(d.dbl('totalOut'))}',
                        'Opening ${platformMoney(d.dbl('opening'))} · in ${platformMoney(d.dbl('totalIn'))} · out ${platformMoney(d.dbl('totalOut'))}'),
                    style: TextStyle(color: onDark, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  if (account.flag('isFrozen')) ...[
                    const SizedBox(height: 6),
                    OpsBadge(tr(context, 'الحساب موقوف', 'Account suspended'), tone: OpsTone.danger),
                  ],
                ]),
              ),
              if (platform.objs('byKind').isNotEmpty) ...[
                OpsSectionTitle(tr(context, 'اللي التطبيق خده من الحساب ده', 'Taken by the platform')),
                OpsCard(
                  child: Column(children: [
                    for (final k in platform.objs('byKind'))
                      _row(isArabic(context) ? k.str('label') : k.str('labelEn', k.str('label')), k.dbl('amount'), k.integer('count')),
                    const Divider(),
                    _row(tr(context, 'الإجمالي', 'Total'), platform.dbl('total'), null, bold: true),
                  ]),
                ),
              ],
              OpsSectionTitle(tr(context, 'حسب النوع', 'By kind')),
              OpsCard(
                child: Column(children: [
                  if (d.objs('byKind').isEmpty)
                    Text(tr(context, 'مفيش حركات في المدة دي', 'No entries in this period'), style: TextStyle(color: AppColors.textMuted))
                  else
                    for (final k in d.objs('byKind')) _row(k.str('label'), k.dbl('amount'), k.integer('count')),
                ]),
              ),
              if (d.objs('withdrawals').isNotEmpty) ...[
                OpsSectionTitle(tr(context, 'السحوبات', 'Withdrawals')),
                for (final w in d.objs('withdrawals'))
                  OpsCard(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${platformMoney(w.dbl('net'))} ${tr(context, 'ج.م', 'EGP')} · ${w.str('destination')}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                          Text(
                            [_when(w.date('createdAt')), if (w.str('transferRef').isNotEmpty) '${tr(context, 'تحويل', 'Ref')} ${w.str('transferRef')}', w.str('rejectReason')]
                                .where((x) => x.isNotEmpty)
                                .join(' · '),
                            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                        ]),
                      ),
                      OpsBadge(
                        switch (w.integer('status')) {
                          0 => tr(context, 'مستني', 'Pending'),
                          1 => tr(context, 'اتحوّل', 'Paid'),
                          3 => tr(context, 'اتلغى', 'Cancelled'),
                          _ => tr(context, 'اترفض', 'Rejected'),
                        },
                        tone: switch (w.integer('status')) {
                          0 => OpsTone.warning,
                          1 => OpsTone.success,
                          _ => OpsTone.danger,
                        },
                      ),
                    ]),
                  ),
              ],
              OpsSectionTitle(tr(context, 'الحركات (الأحدث الأول)', 'Entries (newest first)')),
              if (d.flag('truncated'))
                OpsNote(tr(context, 'المدة فيها حركات كتير، بيظهر أول 1000 بس. اختار مدة أقصر.', 'Only the first 1000 entries are shown.'),
                    tone: OpsTone.warning),
              for (final e in d.objs('entries'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.str('label'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.ink)),
                          if (e.str('description').isNotEmpty)
                            Text(e.str('description'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
                          Text(
                            [
                              _when(e.date('createdAt')),
                              if (e.intOrNull('orderId') != null) '${tr(context, 'طلب', 'Order')} #${e.integer('orderId')}',
                              if (e.intOrNull('serviceRequestId') != null) '${tr(context, 'خدمة', 'Service')} #${e.integer('serviceRequestId')}',
                            ].join(' · '),
                            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${e.dbl('amount') > 0 ? '+' : ''}${platformMoney(e.dbl('amount'))}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: e.dbl('amount') >= 0 ? AppColors.successDark : AppColors.dangerDark,
                            )),
                        Text(tr(context, 'الرصيد ${platformMoney(e.dbl('balanceAfter'))}', 'Bal. ${platformMoney(e.dbl('balanceAfter'))}'),
                            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ]),
                    ]),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, double amount, int? count, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
            child: Text(count == null ? label : '$label ($count)',
                style: TextStyle(fontSize: 13, color: AppColors.ink, fontWeight: bold ? FontWeight.w900 : FontWeight.w600)),
          ),
          Text(platformMoney(amount),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: amount >= 0 ? AppColors.successDark : AppColors.dangerDark,
              )),
        ]),
      );
}
