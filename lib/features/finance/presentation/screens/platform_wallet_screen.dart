import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// محفظة التطبيق (`GET api/FinancialSupervisor/platform-wallet`): الرصيد، واللي دخل وخرج في الفترة
/// لكل نوع (نسب الخدمات، عمولة التجار والتوصيل، رسوم الدفع عند الاستلام، الغرامات، رسوم السحب والشحن،
/// الباقات، والتعويضات)، وكل حركة مع صاحبها.
class PlatformWalletScreen extends StatefulWidget {
  const PlatformWalletScreen({super.key, this.initialKind});

  final String? initialKind;

  @override
  State<PlatformWalletScreen> createState() => _PlatformWalletScreenState();
}

class _PlatformWalletScreenState extends State<PlatformWalletScreen> {
  static const _path = 'api/FinancialSupervisor/platform-wallet';
  static const _periods = ['today', 'week', 'month', '30d'];

  int _period = 2;
  int _direction = 0; // 0 الكل، 1 داخل، 2 خارج
  String? _kind;
  Map<String, dynamic>? _data;
  final _items = <Map<String, dynamic>>[];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  OpsApi get _api => sl<OpsApi>();

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
    _load();
  }

  Map<String, Object?> _query(int page) => {
        'period': _periods[_period],
        if (_kind != null) 'kind': _kind,
        if (_direction == 1) 'direction': 'in',
        if (_direction == 2) 'direction': 'out',
        'page': page,
      };

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: _query(1))));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _data = d;
        _items
          ..clear()
          ..addAll(d.objs('items'));
        _page = 1;
        _hasMore = d.flag('hasMore');
        _loading = false;
      }),
    );
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: _query(_page + 1))));
    if (!mounted) return;
    r.fold(
      (_) => setState(() => _loadingMore = false),
      (d) => setState(() {
        _items.addAll(d.objs('items'));
        _page++;
        _hasMore = d.flag('hasMore');
        _loadingMore = false;
      }),
    );
  }

  String _label(Map<String, dynamic> m) => isArabic(context) ? m.str('label') : m.str('labelEn', m.str('label'));

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return OpsPage(
      title: tr(context, 'محفظة التطبيق', 'Platform wallet'),
      subtitle: tr(context, 'كل نسبة وعمولة ورسوم داخلة، وكل تعويض خارج', 'Every commission and fee in, every payout out'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            children: [
              OpsSegmented(
                labels: [
                  tr(context, 'النهارده', 'Today'),
                  tr(context, '7 أيام', '7 days'),
                  tr(context, 'الشهر', 'Month'),
                  tr(context, '30 يوم', '30 days'),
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
                    Text(tr(context, 'رصيد محفظة التطبيق', 'Platform balance'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                    Text('${platformMoney(d.dbl('balance'))} ${tr(context, 'ج.م', 'EGP')}',
                        style: TextStyle(color: onDark, fontSize: 26, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: Text('${tr(context, 'داخل', 'In')}: ${platformMoney(d.dbl('in'))}',
                            style: TextStyle(color: onDark, fontWeight: FontWeight.w700)),
                      ),
                      Expanded(
                        child: Text('${tr(context, 'خارج', 'Out')}: ${platformMoney(d.dbl('out'))}',
                            style: TextStyle(color: onDark, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ]),
                ),
                OpsSectionTitle(tr(context, 'حسب النوع', 'By kind')),
                OpsCard(
                  child: Column(children: [
                    if (d.objs('byKind').isEmpty)
                      Text(tr(context, 'مفيش حركات في الفترة دي', 'No entries in this period'),
                          style: TextStyle(color: AppColors.textMuted))
                    else
                      for (final k in d.objs('byKind'))
                        InkWell(
                          onTap: () {
                            setState(() => _kind = _kind == k.str('kind') ? null : k.str('kind'));
                            _load();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              Icon(
                                _kind == k.str('kind') ? Icons.filter_alt : Icons.circle,
                                size: _kind == k.str('kind') ? 16 : 8,
                                color: k.dbl('amount') >= 0 ? AppColors.successDark : AppColors.dangerDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('${_label(k)} (${k.integer('count')})',
                                    style: TextStyle(fontSize: 13, color: AppColors.ink, fontWeight: FontWeight.w600)),
                              ),
                              Text(platformMoney(k.dbl('amount')),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: k.dbl('amount') >= 0 ? AppColors.successDark : AppColors.dangerDark,
                                  )),
                            ]),
                          ),
                        ),
                  ]),
                ),
                OpsSectionTitle(
                  tr(context, 'الحركات', 'Entries'),
                  trailing: _kind == null
                      ? null
                      : TextButton(
                          onPressed: () {
                            setState(() => _kind = null);
                            _load();
                          },
                          child: Text(tr(context, 'شيل الفلتر', 'Clear filter')),
                        ),
                ),
                OpsSegmented(
                  labels: [tr(context, 'الكل', 'All'), tr(context, 'داخل', 'In'), tr(context, 'خارج', 'Out')],
                  index: _direction,
                  onChanged: (i) {
                    setState(() => _direction = i);
                    _load();
                  },
                ),
                if (_items.isEmpty)
                  OpsEmpty(text: tr(context, 'مفيش حركات', 'No entries'), icon: Icons.receipt_long_outlined)
                else
                  for (final e in _items) _entry(e),
                if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _entry(Map<String, dynamic> e) {
    final amount = e.dbl('amount');
    final inflow = amount >= 0;
    final at = e.date('createdAt')?.toLocal();
    final who = e.str('userName');
    final kindOf = switch (e.str('userKind')) {
      'merchants' => tr(context, 'تاجر', 'Merchant'),
      'couriers' => tr(context, 'مندوب', 'Courier'),
      'staff' => tr(context, 'مشرف', 'Staff'),
      '' => '',
      _ => tr(context, 'عميل', 'Customer'),
    };
    return OpsCard(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(inflow ? Icons.south_west : Icons.north_east, color: inflow ? AppColors.successDark : AppColors.dangerDark, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_label(e), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink, fontSize: 13.5)),
            Text(e.str('description'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
            Text(
              [
                if (who.isNotEmpty) kindOf.isEmpty ? who : '$who ($kindOf)',
                if (e.intOrNull('orderId') != null) '#${e.integer('orderId')}',
                if (at != null) '${at.year}/${at.month}/${at.day} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
              ].join(' · '),
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ]),
        ),
        Text('${inflow ? '+' : ''}${platformMoney(amount)}',
            style: TextStyle(fontWeight: FontWeight.w900, color: inflow ? AppColors.successDark : AppColors.dangerDark)),
      ]),
    );
  }
}

/// 12,345.5 (السالب بعلامة -).
String platformMoney(double v) {
  final fixed = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = fixed.split('.');
  final d = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && (d.length - i) % 3 == 0) b.write(',');
    b.write(d[i]);
  }
  return '${v < 0 ? '-' : ''}$b${parts.length > 1 ? '.${parts[1]}' : ''}';
}
