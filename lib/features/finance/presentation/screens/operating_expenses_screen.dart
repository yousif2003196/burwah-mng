import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// مصروفات تشغيل التطبيق (`api/FinancialSupervisor/expenses`): كل مصروف بيتسجل بيخرج من محفظة التطبيق
/// (بيظهر فيها كحركة «مصروفات تشغيل»).
class OperatingExpensesScreen extends StatefulWidget {
  const OperatingExpensesScreen({super.key});

  @override
  State<OperatingExpensesScreen> createState() => _OperatingExpensesScreenState();
}

class _OperatingExpensesScreenState extends State<OperatingExpensesScreen> {
  // السيرفر نقل المصروفات لـ api/FinancialAccounts (api/FinancialSupervisor/expenses
  // بتاع كنترولر تاني بشكل بيانات مختلف، فالتسجيل كان بيفشل/يضيع التصنيف).
  static const _listPath = 'api/FinancialAccounts/expensesForFinance';
  static const _path = 'api/FinancialAccounts/expenses';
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
    final r = await OpsApi.guard(() async => asJson(await _api.get(_listPath, query: {'period': _periods[_period]})));
    await FinanceGateRefs.refresh();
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

  /// Accepts Arabic digits (١٢٣) and the Arabic decimal mark too.
  static double _amount(String text) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final b = StringBuffer();
    for (final ch in text.trim().split('')) {
      final i = arabic.indexOf(ch);
      final j = persian.indexOf(ch);
      if (i >= 0) {
        b.write(i);
      } else if (j >= 0) {
        b.write(j);
      } else if (ch == '٫' || ch == ',') {
        b.write('.');
      } else if (ch != ' ' && ch != '٬') {
        b.write(ch);
      }
    }
    return double.tryParse(b.toString()) ?? 0;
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
          final value = _amount(amount.text);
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
      'amount': _amount(amount.text),
      'paidFrom': paidFrom.text.trim(),
      'notes': notes.text.trim(),
    };
    // The controllers are not disposed here: the sheet still rebuilds them
    // during its closing animation, and disposing them now threw an error
    // right after saving.
    if (ok != true || !mounted) return;
    // لو اتبعت للأدمن المصروف مش بيتسجل لسه: بيظهر في البانر فوق «مستني الأدمن».
    final done = await runFinanceCall(context, () => _api.post(_path, body));
    if (done != null && mounted) _load();
  }

  /// طلب تعديل أو إلغاء المصروف ده في بوابة القرارات المالية.
  FinanceGateRef? _gate(Map<String, dynamic> e) => FinanceGateRefs.forItem('api/FinanceControls/expenses/${e.integer('id')}');

  Future<void> _edit(Map<String, dynamic> e) async {
    final categories = _data?.strs('categories') ?? const <String>[];
    final saved = await showOpsSheet<bool>(context, (_) => _EditExpenseSheet(expense: e, categories: categories));
    if (saved == true && mounted) _load();
  }

  Future<void> _void(Map<String, dynamic> e) async {
    final reason = await showReasonSheet(
      context,
      title: tr(context, 'إلغاء المصروف', 'Void expense'),
      subtitle: '${e.str('title')} · ${platformMoney(e.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
      note: tr(context, 'المبلغ هيرجع لمحفظة التطبيق بعد موافقة الأدمن.', 'The amount returns to the platform wallet after admin approval.'),
      presets: const ['اتسجل مرتين', 'المبلغ غلط', 'المصروف ما اتدفعش'],
      confirmLabel: tr(context, 'ابعت للأدمن', 'Send to admin'),
    );
    if (reason == null || !mounted) return;
    final done = await runFinanceCall(context, () => FinanceControlsApi().voidExpense(e.integer('id'), reason));
    if (done != null && mounted) _load();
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
              // مصروفات جديدة اتبعتت للأدمن ولسه ما اتسجلتش.
              FinanceGatePendingBanner(paths: const [_path, 'api/FinancialSupervisor/expenses'], onChanged: _load),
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
                          const SizedBox(height: 6),
                          if (e.flag('voidPending'))
                            OpsBadge(tr(context, 'الإلغاء مستني موافقة الأدمن', 'Void awaiting admin'), tone: OpsTone.warning)
                          else if (_gate(e) case final gate? when !gate.rejected)
                            FinanceGateChip(gate: gate, onChanged: _load)
                          else ...[
                            if (_gate(e) case final gate?) FinanceGateChip(gate: gate, onChanged: _load),
                            Wrap(spacing: 4, children: [
                              TextButton.icon(
                                onPressed: () => _edit(e),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: Text(tr(context, 'تعديل', 'Edit')),
                              ),
                              TextButton.icon(
                                onPressed: () => _void(e),
                                style: TextButton.styleFrom(foregroundColor: AppColors.dangerDark),
                                icon: const Icon(Icons.undo, size: 16),
                                label: Text(tr(context, 'إلغاء', 'Void')),
                              ),
                            ]),
                          ],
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

/// تعديل بيانات مصروف (المبلغ مبيتعدلش: اتلغى وسجّل جديد).
class _EditExpenseSheet extends StatefulWidget {
  const _EditExpenseSheet({required this.expense, required this.categories});

  final Map<String, dynamic> expense;
  final List<String> categories;

  @override
  State<_EditExpenseSheet> createState() => _EditExpenseSheetState();
}

class _EditExpenseSheetState extends State<_EditExpenseSheet> {
  late final _title = TextEditingController(text: widget.expense.str('title'));
  late final _paidFrom = TextEditingController(text: widget.expense.str('paidFrom'));
  late final _notes = TextEditingController(text: widget.expense.str('notes'));
  late String? _category = widget.expense.str('category').isEmpty ? null : widget.expense.str('category');
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _paidFrom.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final done = await runFinanceCall(
      context,
      () => FinanceControlsApi().editExpense(widget.expense.integer('id'), {
        'title': _title.text.trim(),
        'category': _category,
        'paidFrom': _paidFrom.text.trim(),
        'notes': _notes.text.trim(),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'تعديل مصروف', 'Edit expense'),
        subtitle: tr(context, 'المبلغ ${platformMoney(widget.expense.dbl('amount'))} ج.م مبيتعدلش. لو غلط: ألغيه وسجّل جديد.',
            'The amount cannot change. Void it and add a new one.'),
        icon: Icons.edit_note,
        children: [
          OpsField(controller: _title, label: tr(context, 'المصروف', 'What'), onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          OpsLabel(tr(context, 'التصنيف', 'Category')),
          OpsChoiceWrap(
            options: widget.categories,
            isSelected: (x) => x == _category,
            onTap: (x) => setState(() => _category = x),
          ),
          const SizedBox(height: 10),
          OpsField(controller: _paidFrom, label: tr(context, 'اتدفع منين', 'Paid from')),
          const SizedBox(height: 10),
          OpsField(controller: _notes, label: tr(context, 'ملاحظات', 'Notes'), maxLines: 2),
        ],
        actions: [
          OpsButton(
            label: tr(context, 'حفظ', 'Save'),
            busy: _busy,
            onPressed: _busy || _title.text.trim().length < 3 ? null : _save,
          ),
        ],
      );
}
