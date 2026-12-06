import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;

/// مصروفات تشغيل التطبيق (`api/FinancialSupervisor/expenses`): كل مصروف بيتسجل بيخرج من محفظة التطبيق
/// (بيظهر فيها كحركة «مصروفات تشغيل»).
class OperatingExpensesScreen extends StatefulWidget {
  const OperatingExpensesScreen({super.key});

  @override
  State<OperatingExpensesScreen> createState() => _OperatingExpensesScreenState();
}

class _OperatingExpensesScreenState extends State<OperatingExpensesScreen> {
  static const _path = 'api/FinancialSupervisor/expenses';
  static const _periods = ['month', '30d', '90d', 'year'];

  int _period = 0;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  OpsApi get _api => sl<OpsApi>();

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
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: {'period': _periods[_period]})));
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

  Future<void> _add() async {
    final categories = _data?.strs('categories') ?? const <String>[];
    final title = TextEditingController();
    final amount = TextEditingController();
    final paidFrom = TextEditingController();
    final notes = TextEditingController();
    String? category = categories.isEmpty ? null : categories.first;
    final ok = await showOpsSheet<bool>(
      context,
      (c) => StatefulBuilder(
        builder: (c, setSheet) {
          final value = double.tryParse(amount.text.trim()) ?? 0;
          return OpsSheetBody(
            title: tr(context, 'تسجيل مصروف', 'Add expense'),
            subtitle: tr(context, 'المبلغ هيخرج من محفظة التطبيق', 'Comes out of the platform wallet'),
            icon: Icons.receipt_long_outlined,
            iconTone: OpsTone.warning,
            children: [
              OpsField(controller: title, label: tr(context, 'المصروف', 'What'), hint: tr(context, 'مثلًا: اشتراك السيرفر شهر 12', 'e.g. server, December'), onChanged: (_) => setSheet(() {})),
              const SizedBox(height: 10),
              OpsLabel(tr(context, 'التصنيف', 'Category')),
              OpsChoiceWrap(
                options: categories,
                isSelected: (x) => x == category,
                onTap: (x) => setSheet(() => category = x),
              ),
              const SizedBox(height: 10),
              OpsField(
                controller: amount,
                label: tr(context, 'المبلغ (ج.م)', 'Amount (EGP)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setSheet(() {}),
              ),
              const SizedBox(height: 10),
              OpsField(controller: paidFrom, label: tr(context, 'اتدفع منين (اختياري)', 'Paid from (optional)'), hint: tr(context, 'حساب البنك، محفظة كاش...', 'Bank account, cash wallet...')),
              const SizedBox(height: 10),
              OpsField(controller: notes, label: tr(context, 'ملاحظات (اختياري)', 'Notes (optional)'), maxLines: 2),
            ],
            actions: [
              OpsButton(
                label: tr(context, 'تسجيل', 'Save'),
                onPressed: title.text.trim().length >= 3 && value > 0 ? () => Navigator.pop(c, true) : null,
              ),
            ],
          );
        },
      ),
    );
    final body = {
      'title': title.text.trim(),
      'category': category,
      'amount': double.tryParse(amount.text.trim()) ?? 0,
      'paidFrom': paidFrom.text.trim(),
      'notes': notes.text.trim(),
    };
    for (final c in [title, amount, paidFrom, notes]) {
      c.dispose();
    }
    if (ok != true || !mounted) return;
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post(_path, body));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (done && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return OpsPage(
      title: tr(context, 'مصروفات التشغيل', 'Operating expenses'),
      subtitle: tr(context, 'بتخرج من محفظة التطبيق', 'Paid from the platform wallet'),
      actions: [
        IconButton(
          tooltip: tr(context, 'تسجيل مصروف', 'Add expense'),
          icon: const Icon(Icons.add_circle_outline),
          onPressed: d == null ? null : _add,
        ),
      ],
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSegmented(
              labels: [tr(context, 'الشهر', 'Month'), tr(context, '30 يوم', '30d'), tr(context, '90 يوم', '90d'), tr(context, 'سنة', 'Year')],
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
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, 'الإجمالي (${d.integer('count')} مصروف)', 'Total (${d.integer('count')})'),
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  Text('${platformMoney(d.dbl('total'))} ${tr(context, 'ج.م', 'EGP')}',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.dangerDark)),
                  const SizedBox(height: 8),
                  for (final c in d.objs('byCategory'))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text('${c.str('category')} (${c.integer('count')})', style: TextStyle(fontSize: 13, color: AppColors.ink))),
                        Text(platformMoney(c.dbl('amount')), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                      ]),
                    ),
                ]),
              ),
              OpsButton(label: tr(context, 'تسجيل مصروف جديد', 'Add expense'), icon: Icons.add, onPressed: _add),
              const SizedBox(height: 12),
              if (d.objs('items').isEmpty)
                OpsEmpty(text: tr(context, 'مفيش مصروفات في المدة دي', 'No expenses in this period'), icon: Icons.receipt_long_outlined)
              else
                for (final e in d.objs('items'))
                  OpsCard(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                          Text(
                            [
                              e.str('category'),
                              e.str('paidFrom'),
                              if (e.date('createdAt') != null)
                                '${e.date('createdAt')!.toLocal().year}/${e.date('createdAt')!.toLocal().month}/${e.date('createdAt')!.toLocal().day}',
                              e.str('createdBy'),
                            ].where((x) => x.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                          if (e.str('notes').isNotEmpty)
                            Text(e.str('notes'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ]),
                      ),
                      Text('-${platformMoney(e.dbl('amount'))}', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.dangerDark)),
                    ]),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
